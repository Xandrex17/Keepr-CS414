/// Use --dart-define=KEEPR_API_URL=http://10.0.2.2:8000 for Android local development.
const keeprApiUrl = String.fromEnvironment(
  'KEEPR_API_URL',
  defaultValue: 'https://keepr-intelligence-api.onrender.com',
);

Uri get keeprApiBaseUri =>
    Uri.parse(keeprApiUrl.endsWith('/') ? keeprApiUrl : '$keeprApiUrl/');
