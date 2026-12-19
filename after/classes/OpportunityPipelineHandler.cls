/**
 * Keeps Account.Open_Pipeline__c and Account.Open_Opportunity_Count__c in step
 * with the account's open opportunities.
 *
 * Uses at most two queries and one update per trigger batch, whatever its size.
 *
 * "without sharing" is deliberate: the totals must include every opportunity,
 * not only those the current user can see.
 */
public without sharing class OpportunityPipelineHandler {

    /**
     * @param newOpps Trigger.new (null on delete)
     * @param oldMap  Trigger.oldMap (null on insert and undelete)
     */
    public static void run(List<Opportunity> newOpps, Map<Id, Opportunity> oldMap) {
        Set<Id> accountIds = findAffectedAccounts(newOpps, oldMap);
        if (!accountIds.isEmpty()) {
            recalculate(accountIds);
        }
    }

    private static Set<Id> findAffectedAccounts(
        List<Opportunity> newOpps,
        Map<Id, Opportunity> oldMap
    ) {
        Set<Id> accountIds = new Set<Id>();

        if (newOpps == null) {
            // Delete
            for (Opportunity oldOpp : oldMap.values()) {
                accountIds.add(oldOpp.AccountId);
            }
        } else {
            for (Opportunity opp : newOpps) {
                Opportunity oldOpp = oldMap == null ? null : oldMap.get(opp.Id);
                if (oldOpp == null) {
                    // Insert or undelete
                    accountIds.add(opp.AccountId);
                } else if (affectsTotals(opp, oldOpp)) {
                    // On a move, both the old and the new account need updating
                    accountIds.add(opp.AccountId);
                    accountIds.add(oldOpp.AccountId);
                }
            }
        }

        accountIds.remove(null);
        return accountIds;
    }

    private static Boolean affectsTotals(Opportunity opp, Opportunity oldOpp) {
        return opp.Amount != oldOpp.Amount
            || opp.StageName != oldOpp.StageName
            || opp.AccountId != oldOpp.AccountId;
    }

    private static void recalculate(Set<Id> accountIds) {
        // Lock the accounts before summing, so two simultaneous saves
        // cannot overwrite each other with a stale total.
        Map<Id, Account> accounts = new Map<Id, Account>([
            SELECT Id, Open_Pipeline__c, Open_Opportunity_Count__c
            FROM Account
            WHERE Id IN :accountIds
            FOR UPDATE
        ]);

        Map<Id, AggregateResult> totals = new Map<Id, AggregateResult>();
        for (AggregateResult row : [
            SELECT AccountId acctId, COUNT(Id) openCount, SUM(Amount) openTotal
            FROM Opportunity
            WHERE AccountId IN :accountIds AND IsClosed = false
            GROUP BY AccountId
        ]) {
            totals.put((Id) row.get('acctId'), row);
        }

        List<Account> changed = new List<Account>();
        for (Account acc : accounts.values()) {
            // No row means the account has no open opportunities left
            AggregateResult row = totals.get(acc.Id);
            Decimal openTotal = row == null ? 0 : (Decimal) row.get('openTotal');
            Integer openCount = row == null ? 0 : (Integer) row.get('openCount');
            if (openTotal == null) {
                openTotal = 0; // every open opportunity has a blank Amount
            }

            if (acc.Open_Pipeline__c != openTotal || acc.Open_Opportunity_Count__c != openCount) {
                acc.Open_Pipeline__c = openTotal;
                acc.Open_Opportunity_Count__c = openCount;
                changed.add(acc);
            }
        }

        if (!changed.isEmpty()) {
            update changed;
        }
    }
}
