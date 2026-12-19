// Creates 200 opportunities on one account, prints the limits used, then cleans up.
// BEFORE: stops with "Too many SOQL queries: 101" and saves nothing.
// AFTER:  completes and prints the totals.
String stage = [
    SELECT ApiName FROM OpportunityStage
    WHERE IsActive = true AND IsClosed = false
    ORDER BY SortOrder LIMIT 1
].ApiName;

Account acc = new Account(Name = 'Trigger Rescue Demo');
insert acc;

List<Opportunity> opps = new List<Opportunity>();
for (Integer i = 1; i <= 200; i++) {
    opps.add(new Opportunity(
        Name = 'Demo ' + i, AccountId = acc.Id, Amount = 100,
        StageName = stage, CloseDate = Date.today().addDays(30)
    ));
}

Integer queriesBefore = Limits.getQueries();
Integer dmlBefore = Limits.getDmlStatements();
insert opps;
Integer queriesUsed = Limits.getQueries() - queriesBefore;
Integer dmlUsed = Limits.getDmlStatements() - dmlBefore;

acc = [SELECT Open_Pipeline__c, Open_Opportunity_Count__c FROM Account WHERE Id = :acc.Id];
System.debug('DEMO queries used: ' + queriesUsed);
System.debug('DEMO DML statements used (including this insert): ' + dmlUsed);
System.debug('DEMO open pipeline: ' + acc.Open_Pipeline__c);
System.debug('DEMO open count: ' + acc.Open_Opportunity_Count__c);

delete acc; // also deletes its opportunities
