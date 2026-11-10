class Wallet {
  const Wallet({
    required this.id,
    required this.name,
    required this.icon,  
    this.isGroup = false,
    this.memberCount = 1,
  });

  final int id;
  final String name;
  final String icon;
  final bool isGroup;
  final int memberCount;
}