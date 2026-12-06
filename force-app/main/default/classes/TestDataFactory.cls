@isTest
public class TestDataFactory {

    private static Integer counter = 0;

    public static Account createAccount() {
        Account a = new Account(Name = 'Test Account');
        insert a;
        return a;
    }

    public static Contact createContact(Id accountId) {
        Contact c = new Contact(
            FirstName = 'Test',
            LastName = 'Customer',
            Email = 'test.customer@example.com',
            AccountId = accountId
        );
        insert c;
        return c;
    }

    public static Technician__c createTechnician(
            String name, String skills, String status,
            Decimal lat, Decimal lng, Integer maxJobs) {

        Technician__c t = new Technician__c(
            Name = name,
            Skills__c = skills,
            Status__c = status,
            Location__Latitude__s = lat,
            Location__Longitude__s = lng,
            Max_Jobs_Per_Day__c = maxJobs
        );
        insert t;
        return t;
    }

    // Builds a job in memory. Skip_Notifications__c keeps the email flow out of tests.
    public static Work_Order__c buildWorkOrder(
            Id accountId, Id contactId, String serviceType,
            Decimal lat, Decimal lng, Datetime scheduled) {

        counter++;
        return new Work_Order__c(
            Ext_Id__c = 'TEST' + counter,
            Account__c = accountId,
            Contact__c = contactId,
            Service_Type__c = serviceType,
            Priority__c = 'Medium',
            Status__c = 'New',
            Skip_Notifications__c = true,
            Service_Street__c = 'Test Street',
            Service_City__c = 'Hyderabad',
            Service_Postal_Code__c = '500081',
            Service_Location__Latitude__s = lat,
            Service_Location__Longitude__s = lng,
            Scheduled_Date__c = scheduled
        );
    }
}