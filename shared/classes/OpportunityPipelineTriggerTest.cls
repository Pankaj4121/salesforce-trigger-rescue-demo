/**
 * Tests the behaviour, not the implementation, so the same class runs
 * against both the "before" and the "after" trigger.
 */
@IsTest
private class OpportunityPipelineTriggerTest {

    private static final Integer BULK_SIZE = 200;

    private static final String OPEN_STAGE = [
        SELECT ApiName FROM OpportunityStage
        WHERE IsActive = true AND IsClosed = false
        ORDER BY SortOrder LIMIT 1
    ].ApiName;

    private static final String WON_STAGE = [
        SELECT ApiName FROM OpportunityStage
        WHERE IsActive = true AND IsClosed = true AND IsWon = true
        ORDER BY SortOrder LIMIT 1
    ].ApiName;

    @TestSetup
    static void createAccounts() {
        insert new List<Account>{
            new Account(Name = 'Northwind Bakery'),
            new Account(Name = 'Zephyr Robotics')
        };
    }

    @IsTest
    static void singleInsertSetsTotals() {
        Account acc = getAccount('Northwind Bakery');

        Test.startTest();
        insert newOpp(acc.Id, 500);
        Test.stopTest();

        assertTotals('Northwind Bakery', 500, 1);
    }

    @IsTest
    static void bulkInsertStaysWithinLimits() {
        Account acc = getAccount('Northwind Bakery');
        List<Opportunity> opps = newOpps(acc.Id, 100, BULK_SIZE);

        Test.startTest();
        insert opps;
        Integer queriesUsed = Limits.getQueries();
        Test.stopTest();

        Assert.isTrue(queriesUsed <= 10, 'Queries must not grow with records: ' + queriesUsed);
        assertTotals('Northwind Bakery', 100 * BULK_SIZE, BULK_SIZE);
    }

    @IsTest
    static void bulkCloseClearsTotals() {
        Account acc = getAccount('Northwind Bakery');
        List<Opportunity> opps = newOpps(acc.Id, 100, BULK_SIZE);
        insert opps;

        for (Opportunity opp : opps) {
            opp.StageName = WON_STAGE;
        }
        Test.startTest();
        update opps;
        Test.stopTest();

        assertTotals('Northwind Bakery', 0, 0);
    }

    @IsTest
    static void amountChangeUpdatesTotal() {
        Account acc = getAccount('Northwind Bakery');
        Opportunity opp = newOpp(acc.Id, 500);
        insert opp;

        opp.Amount = 750;
        Test.startTest();
        update opp;
        Test.stopTest();

        assertTotals('Northwind Bakery', 750, 1);
    }

    @IsTest
    static void movingAccountUpdatesBothAccounts() {
        Account oldAccount = getAccount('Northwind Bakery');
        Account newAccount = getAccount('Zephyr Robotics');
        Opportunity opp = newOpp(oldAccount.Id, 500);
        insert opp;

        opp.AccountId = newAccount.Id;
        Test.startTest();
        update opp;
        Test.stopTest();

        assertTotals('Northwind Bakery', 0, 0);
        assertTotals('Zephyr Robotics', 500, 1);
    }

    @IsTest
    static void deleteAndUndeleteUpdateTotals() {
        Account acc = getAccount('Northwind Bakery');
        List<Opportunity> opps = newOpps(acc.Id, 100, 2);
        insert opps;

        Test.startTest();
        delete opps[0];
        assertTotals('Northwind Bakery', 100, 1);

        undelete opps[0];
        Test.stopTest();

        assertTotals('Northwind Bakery', 200, 2);
    }

    @IsTest
    static void blankAmountCountsAsZero() {
        Account acc = getAccount('Northwind Bakery');

        Test.startTest();
        insert newOpp(acc.Id, null);
        Test.stopTest();

        assertTotals('Northwind Bakery', 0, 1);
    }

    @IsTest
    static void opportunityWithoutAccountIsIgnored() {
        Opportunity opp = newOpp(null, 500);

        Test.startTest();
        insert opp;
        Test.stopTest();

        Assert.isNotNull(opp.Id, 'The opportunity should save without an account');
    }

    @IsTest
    static void unrelatedChangeRunsNoQueries() {
        Account acc = getAccount('Northwind Bakery');
        Opportunity opp = newOpp(acc.Id, 500);
        insert opp;

        opp.Description = 'Only the description changed';
        Test.startTest();
        update opp;
        Integer queriesUsed = Limits.getQueries();
        Test.stopTest();

        Assert.areEqual(0, queriesUsed, 'No recalculation is needed for this change');
        assertTotals('Northwind Bakery', 500, 1);
    }

    private static Account getAccount(String name) {
        return [
            SELECT Id, Open_Pipeline__c, Open_Opportunity_Count__c
            FROM Account
            WHERE Name = :name
        ];
    }

    private static Opportunity newOpp(Id accountId, Decimal amount) {
        return new Opportunity(
            Name = 'Demo opportunity',
            AccountId = accountId,
            Amount = amount,
            StageName = OPEN_STAGE,
            CloseDate = Date.today().addDays(30)
        );
    }

    private static List<Opportunity> newOpps(Id accountId, Decimal amount, Integer howMany) {
        List<Opportunity> opps = new List<Opportunity>();
        for (Integer i = 0; i < howMany; i++) {
            opps.add(newOpp(accountId, amount));
        }
        return opps;
    }

    private static void assertTotals(String accountName, Decimal total, Decimal openCount) {
        Account acc = getAccount(accountName);
        Assert.areEqual(total, acc.Open_Pipeline__c, 'Open pipeline on ' + accountName);
        Assert.areEqual(openCount, acc.Open_Opportunity_Count__c, 'Open count on ' + accountName);
    }
}
