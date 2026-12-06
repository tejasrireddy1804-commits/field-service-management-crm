public with sharing class GeocodeAndAssignQueueable
        implements Queueable, Database.AllowsCallouts {

    private static final Integer BATCH_SIZE = 10;
    private static final Integer MAX_ATTEMPTS = 3;
    private static final Integer RETRY_DELAY_MINUTES = 5;   // use 1 while testing

    private List<Id> jobIds;

    public GeocodeAndAssignQueueable(List<Id> jobIds) {
        this.jobIds = jobIds;
    }

    public void execute(QueueableContext context) {

        if (jobIds == null || jobIds.isEmpty()) {
            return;
        }

        // Handle the first batch now, keep the rest for the next run
        List<Id> thisRun = new List<Id>();
        List<Id> remaining = new List<Id>();
        for (Integer i = 0; i < jobIds.size(); i++) {
            if (i < BATCH_SIZE) {
                thisRun.add(jobIds[i]);
            } else {
                remaining.add(jobIds[i]);
            }
        }

        // Only jobs that still need work
        List<Work_Order__c> jobs = [
            SELECT Id, Name, OwnerId, Priority__c, Status__c,
                   Service_Type__c, Scheduled_Date__c,
                   Service_Street__c, Service_City__c, Service_Postal_Code__c,
                   Service_Location__Latitude__s, Service_Location__Longitude__s,
                   Technician__c, Assignment_Attempts__c
            FROM Work_Order__c
            WHERE Id IN :thisRun
              AND Status__c = 'New'
              AND Technician__c = null
        ];

        // STEP 1: all callouts first (no saving yet) and count the attempt
        List<Work_Order__c> located = new List<Work_Order__c>();
        List<Work_Order__c> notLocated = new List<Work_Order__c>();

        for (Work_Order__c wo : jobs) {
            Integer previous = wo.Assignment_Attempts__c == null
                ? 0 : Integer.valueOf(wo.Assignment_Attempts__c);
            wo.Assignment_Attempts__c = previous + 1;

            Boolean hasCoordinates = wo.Service_Location__Latitude__s != null
                && wo.Service_Location__Longitude__s != null;

            if (!hasCoordinates) {
                String address = GeocodingService.buildAddress(wo);
                GeocodingService.GeoResult result = GeocodingService.geocode(address);

                if (result != null) {
                    wo.Service_Location__Latitude__s = result.latitude;
                    wo.Service_Location__Longitude__s = result.longitude;
                    hasCoordinates = true;
                }
            }

            if (hasCoordinates) {
                located.add(wo);
            } else {
                notLocated.add(wo);
            }
        }

        // STEP 2: your Week 3 assignment logic (sets fields in memory)
        if (!located.isEmpty()) {
            TechnicianAssignmentService.assignTechnicians(located);
        }

        // STEP 3: save everything once (this fires your flows, e.g. the email)
        List<Work_Order__c> toSave = new List<Work_Order__c>();
        toSave.addAll(located);
        toSave.addAll(notLocated);

        List<Database.SaveResult> results = new List<Database.SaveResult>();
        if (!toSave.isEmpty()) {
            results = Database.update(toSave, false);
        }

        // STEP 4: decide for each job: done, retry, or Task
        List<Id> retryIds = new List<Id>();
        List<Work_Order__c> needTask = new List<Work_Order__c>();

        for (Integer i = 0; i < toSave.size(); i++) {
            Work_Order__c wo = toSave[i];

            if (!results[i].isSuccess()) {
                System.debug(LoggingLevel.ERROR, 'Update failed for ' + wo.Name
                    + ': ' + results[i].getErrors()[0].getMessage());
                needTask.add(wo);     // do not retry a job that cannot be saved
                continue;
            }

            if (wo.Technician__c != null) {
                continue;             // assigned, nothing more to do
            }

            if (Integer.valueOf(wo.Assignment_Attempts__c) >= MAX_ATTEMPTS) {
                needTask.add(wo);     // out of attempts
            } else {
                retryIds.add(wo.Id);  // try again later
            }
        }

        UnassignedJobTaskService.createTasks(needTask);

        // STEP 5: only ONE child job is allowed, so merge both lists
        List<Id> nextIds = new List<Id>();
        nextIds.addAll(remaining);
        nextIds.addAll(retryIds);

        if (!nextIds.isEmpty() && !Test.isRunningTest()){
            AsyncOptions options = new AsyncOptions();
            // Wait only if this next run is purely a retry
            if (remaining.isEmpty()) {
                options.MinimumQueueableDelayInMinutes = RETRY_DELAY_MINUTES;
            }
            System.enqueueJob(new GeocodeAndAssignQueueable(nextIds), options);
        }
    }
}