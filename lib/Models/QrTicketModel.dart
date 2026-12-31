class QrTicketModel {
  String token = '';
  int slotSeconds = 20;
  DateTime expiresAt = DateTime(2000);

  QrTicketModel();

  factory QrTicketModel.fromJson(Map<String, dynamic> json) {
    QrTicketModel ticket = QrTicketModel();
    ticket.token = json['token'];
    ticket.slotSeconds = json['slotSeconds'];
    // Tính theo giờ của điện thoại, vì có thể lệch giờ server
    ticket.expiresAt = DateTime.now().add(Duration(milliseconds: json['validForMs']));
    return ticket;
  }

  int secondsLeft(DateTime now) {
    int milliseconds = expiresAt.difference(now).inMilliseconds;
    if (milliseconds <= 0) return 0;
    return (milliseconds / 1000).ceil();
  }
}
