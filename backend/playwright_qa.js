async (page) => {
  const checks = [];
  const record = (name, pass, detail) => { checks.push({name, pass, detail}); if (!pass) throw new Error(name + ': ' + JSON.stringify(detail)); };
  await page.goto('http://127.0.0.1:8000/docs');
  record('Swagger loads', await page.title() === 'Keepr API - Swagger UI');
  await page.locator('.opblock').first().waitFor({timeout:30000});
  const ids = await page.locator('.opblock').evaluateAll(es => es.map(e => e.id));
  record('Seven documented API operations', ids.length === 7, ids.length);
  for (const id of ids) {
    const block = page.locator('[id="' + id + '"]');
    await block.locator('.opblock-summary').click();
    await block.getByRole('button', {name:'Try it out', exact:true}).click();
    if (id.includes('analyze_live')) await block.locator('textarea').fill(JSON.stringify({transactions:[
      {name:'[Food] Lunch',amount:150,type:'expense'}, {name:'[Transport] Jeep',amount:50,type:'expense'},
      {name:'Salary',amount:1000,type:'income'}]}));
    if (id.includes('predict')) await block.locator('textarea').fill(JSON.stringify({name:'Jollibee chickenjoy',amount:150,wallet_type:'solo'}));
    await block.getByRole('button',{name:'Execute',exact:true}).click();
    const status = block.locator('.live-responses-table td.response-col_status:not(.col_header)');
    await status.waitFor({timeout:20000});
    const raw = await block.locator('.live-responses-table .response-col_description .highlight-code').first().innerText();
    const body = JSON.parse(raw.slice(raw.indexOf('{')));
    record('Swagger execute ' + id, (await status.innerText()).trim() === '200');
    if (id.includes('analyze_live')) record('Swagger separates income/expense and computes shares', body.total_expense_php===200 && body.total_income_php===1000 && body.category_comparison[0].user_share_pct===75);
    if (id.includes('predict')) record('Smart Tag suggestion requires confirmation', body.action==='suggest' && body.deployment_enabled && body.release_stage==='smart_tag' && body.requires_confirmation);
    await block.locator('.opblock-summary').click();
  }
  const edge = await page.evaluate(async () => {
    const checks=[];
    const check=async(name,path,body,expected=200,verify=()=>true)=>{
      const r=await fetch(path,body===undefined?{}:{method:'POST',headers:{'Content-Type':'application/json'},body:typeof body==='string'?body:JSON.stringify(body)});
      const text=await r.text(); let data; try { data=JSON.parse(text); } catch {data=text;}
      checks.push({name,status:r.status,pass:r.status===expected&&verify(data)});
    };
    await check('OpenAPI paths','/openapi.json',undefined,200,d=>Object.keys(d.paths).length===7);
    await check('manual wins','/api/ai/predict',{name:'Jollibee chickenjoy',amount:150,wallet_type:'group',selected_category:'Transport'},200,d=>d.action==='manual'&&d.category==='Transport');
    await check('Smart Tag health metadata','/health',undefined,200,d=>d.release_stage==='smart_tag'&&d.deployment_enabled&&!d.validated_deployment_enabled);
    await check('Runtime and artifact identity','/health',undefined,200,d=>d.runtime.python.startsWith('3.12.')&&d.runtime.scikit_learn==='1.10.0'&&d.classifier_sha256==='86d25a9c254447d19b4e1fedb118758315ec14ee4520e6a94c411d736be41975');
    const personal={name:'Lunch',amount:500,selected_category:'Food'};
    await check('Personal history outlier','/api/ai/predict',{...personal,history_amounts:[90,100,100,110,120]},200,d=>d.is_anomaly&&d.anomaly_detection_enabled&&d.category==='Food');
    await check('Personal history normal','/api/ai/predict',{...personal,amount:100,history_amounts:[90,100,100,110,120]},200,d=>!d.is_anomaly&&d.anomaly_detection_enabled);
    await check('Insufficient history','/api/ai/predict',{...personal,history_amounts:[90,100,110,120]},200,d=>!d.is_anomaly&&!d.anomaly_detection_enabled);
    await check('Allowance warning','/api/ai/predict',{...personal,allowance_php:200},200,d=>d.is_anomaly&&d.alert.includes('allowance'));
    await check('Reject negative history','/api/ai/predict',{...personal,history_amounts:[-1]},422);
    await check('Reject infinite allowance','/api/ai/predict',{...personal,allowance_php:'Infinity'},422);
    for (const [name,body] of [
      ['blank',{name:'   ',amount:1}], ['tag only',{name:'[Food]',amount:1}],
      ['negative',{name:'Lunch',amount:-1}], ['wallet',{name:'Lunch',amount:1,wallet_type:'shared'}],
      ['category',{name:'Lunch',amount:1,selected_category:'Invalid'}], ['missing amount',{name:'Lunch'}],
      ['long name',{name:'x'.repeat(121),amount:1}], ['infinite string',{name:'Lunch',amount:'Infinity'}]
    ]) await check('predict '+name,'/api/ai/predict',body,422);
    for (const token of ['NaN','Infinity','-Infinity','1e999']) {
      await check('predict raw '+token,'/api/ai/predict','{"name":"Lunch","amount":'+token+'}',422);
      await check('analyze raw '+token,'/api/ds/analyze-live','{"transactions":[{"name":"Lunch","amount":'+token+'}]}',422);
    }
    await check('bad region','/api/ds/benchmarks?region=invalid',undefined,400);
    await check('bad decile','/api/ds/benchmarks?decile=invalid',undefined,400);
    await check('empty transactions','/api/ds/analyze-live',{},200,d=>d.source==='dataset_fallback');
    await check('income only','/api/ds/analyze-live',{transactions:[{name:'Salary',amount:1000,type:'income'}]},200,d=>d.total_income_php===1000&&d.total_expense_php===0);
    await check('untagged expense','/api/ds/analyze-live',{transactions:[{name:'Mystery purchase',amount:25}]},200,d=>d.category_comparison[0].category==='Others');
    for (const [name,tx] of [['negative',{name:'Lunch',amount:-1}],['type',{name:'Lunch',amount:1,type:'transfer'}],['timestamp',{name:'Lunch',amount:1,timestamp:'2026-12-10'}],['blank',{name:' ',amount:1}]])
      await check('analyze '+name,'/api/ds/analyze-live',{transactions:[tx]},422);
    const locations=await (await fetch('/api/ds/locations')).json();
    for(const region of ['City of Las Piñas','City of Parañaque']) {
      const actual=locations.locations.find(x=>x.toLowerCase().replace(/^\.\./,'').trim()===region.toLowerCase());
      await check('location '+region,'/api/ds/benchmarks?region='+encodeURIComponent(actual||region)+'&decile=1st%20Decile',undefined,200,d=>Object.keys(d.keepr_category_benchmarks).length===10);
    }
    const cors=await fetch('http://127.0.0.1:8001/health');
    checks.push({name:'CORS across local origins',pass:cors.ok});
    return checks;
  });
  for(const item of edge) record(item.name,item.pass,item.status);
  await page.goto('http://127.0.0.1:8001/docs');
  const offline = await page.evaluate(async()=>{
    const checks=[];
    for(const path of ['/api/ds/macro-benchmarks','/api/ds/insights']){
      const r=await fetch(path);const d=await r.json();
      checks.push({name:'Forced upstream timeout '+path,pass:r.status===200&&(d.macro||d).is_cached_fallback===true});
    }
    for(const name of ['GCash payment','SM purchase','Shopee order']){
      const r=await fetch('/api/ai/predict',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({name,amount:150})});const d=await r.json();
      checks.push({name:'Enabled inference abstains '+name,pass:r.status===200&&d.action==='choose_category'&&d.deployment_enabled===true});
    }
    const r=await fetch('/api/ai/predict',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({name:'Jollibee chickenjoy',amount:150})});const d=await r.json();
    checks.push({name:'Enabled actual classifier suggests Food',pass:r.status===200&&d.action==='suggest'&&d.category==='Food'});
    return checks;
  });
  for(const item of offline) record(item.name,item.pass);
  await page.goto('http://127.0.0.1:8000/docs');
  return {tool:'Playwright MCP',checked_at:new Date().toISOString(),passed:checks.length,checks};
}
