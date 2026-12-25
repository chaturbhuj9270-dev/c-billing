/// True when a record still holds what was just uploaded.
///
/// An upload takes a moment, and the record can be edited meanwhile. Marking
/// it as synced then would leave the edit on this device for ever, so it must
/// stay waiting. `updatedAt` is left out: it is a stamp, not content.
bool sameContentAsSent(Map<String, dynamic> sent, Map<String, dynamic> now) =>
    (Map.of(sent)..remove('updatedAt')).toString() ==
    (Map.of(now)..remove('updatedAt')).toString();
