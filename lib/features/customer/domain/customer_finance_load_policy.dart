/// Customer finance (wallet) load rules.
///
/// Opening finance may repair the ledger once. A silent reload after
/// [DashboardRefreshService] must only re-read. Repair writes the customer
/// row and notifies customer listeners; if that reload repaired again the
/// wallet screen would freeze in a repair/refresh loop.
bool customerFinanceShouldRepairLedger({required bool silent}) => !silent;
