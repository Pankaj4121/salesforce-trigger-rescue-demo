// BEFORE: deliberately broken, for the demo only.
// Works for one record in the UI, fails on a bulk import.
trigger OpportunityPipelineTrigger on Opportunity (after insert, after update) {
    for (Opportunity opp : Trigger.new) {
        if (opp.AccountId == null) {
            continue;
        }

        // Problem 1: two queries per record. The limit is 100 per transaction.
        Account acc = [SELECT Id FROM Account WHERE Id = :opp.AccountId];
        List<Opportunity> openOpps = [
            SELECT Amount
            FROM Opportunity
            WHERE AccountId = :opp.AccountId AND IsClosed = false
        ];

        Decimal total = 0;
        for (Opportunity openOpp : openOpps) {
            total += openOpp.Amount == null ? 0 : openOpp.Amount;
        }
        acc.Open_Pipeline__c = total;
        acc.Open_Opportunity_Count__c = openOpps.size();

        // Problem 2: one DML statement per record. The limit is 150.
        update acc;
    }
    // Problem 3: deletes, undeletes and moves between accounts
    // leave the old totals behind.
}
