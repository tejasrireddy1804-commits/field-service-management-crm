public with sharing class TechnicianAssignmentService {

    public static void assignTechnicians(List<Work_Order__c> orders) {

        // Query 1: all available technicians (outside any loop)
        List<Technician__c> technicians = [
            SELECT Id, Name, Skills__c, Max_Jobs_Per_Day__c,
                   Location__Latitude__s, Location__Longitude__s
            FROM Technician__c
             WHERE Status__c IN ('Available', 'Busy')
        ];

        if (technicians.isEmpty()) {
            return;
        }

        // Query 2: jobs already booked, counted per technician per day
        Map<String, Integer> jobCounts = getExistingJobCounts(orders, technicians);

        for (Work_Order__c wo : orders) {
            String dateKey = getDateKey(wo.Scheduled_Date__c);

            Technician__c best =
                findNearestTechnician(wo, technicians, jobCounts, dateKey);

            if (best != null) {
                wo.Technician__c = best.Id;
                wo.Status__c = 'Assigned';

                // Count this job so later jobs in the same batch see it
                String key = best.Id + '|' + dateKey;
                jobCounts.put(key, getCount(jobCounts, key) + 1);
            }
        }
    }

    private static Technician__c findNearestTechnician(
            Work_Order__c wo,
            List<Technician__c> technicians,
            Map<String, Integer> jobCounts,
            String dateKey) {

        if (wo.Service_Location__Latitude__s == null
                || wo.Service_Location__Longitude__s == null) {
            return null;
        }

        Location jobLocation = Location.newInstance(
            wo.Service_Location__Latitude__s,
            wo.Service_Location__Longitude__s
        );

        Technician__c best = null;
        Double bestDistance = null;

        for (Technician__c t : technicians) {

            // Rule 2: skill
            if (!hasSkill(t, wo.Service_Type__c)) {
                continue;
            }

            if (t.Location__Latitude__s == null
                    || t.Location__Longitude__s == null) {
                continue;
            }

            // Rule 3: daily capacity (blank Max Jobs means no limit)
            if (t.Max_Jobs_Per_Day__c != null) {
                Integer booked = getCount(jobCounts, t.Id + '|' + dateKey);
                if (booked >= t.Max_Jobs_Per_Day__c) {
                    continue;
                }
            }

            Location techLocation = Location.newInstance(
                t.Location__Latitude__s,
                t.Location__Longitude__s
            );

            Double distance = jobLocation.getDistance(techLocation, 'km');

            // Rule 4: closest wins
            if (bestDistance == null || distance < bestDistance) {
                bestDistance = distance;
                best = t;
            }
        }

        return best;
    }

    // Counts existing Assigned / In Progress jobs per technician per day
    private static Map<String, Integer> getExistingJobCounts(
            List<Work_Order__c> orders, List<Technician__c> technicians) {

        Map<String, Integer> counts = new Map<String, Integer>();

        // Find the earliest and latest date among the new jobs
        Date minDate = null;
        Date maxDate = null;
        for (Work_Order__c wo : orders) {
            if (wo.Scheduled_Date__c == null) {
                continue;
            }
            Date d = toLocalDate(wo.Scheduled_Date__c);
            if (minDate == null || d < minDate) { minDate = d; }
            if (maxDate == null || d > maxDate) { maxDate = d; }
        }

        if (minDate == null) {
            return counts;
        }

        Set<Id> technicianIds = new Set<Id>();
        for (Technician__c t : technicians) {
            technicianIds.add(t.Id);
        }

        Datetime rangeStart =
            Datetime.newInstance(minDate, Time.newInstance(0, 0, 0, 0));
        Datetime rangeEnd =
            Datetime.newInstance(maxDate.addDays(1), Time.newInstance(0, 0, 0, 0));

        for (Work_Order__c existing : [
                SELECT Technician__c, Scheduled_Date__c
                FROM Work_Order__c
                WHERE Technician__c IN :technicianIds
                  AND Status__c IN ('Assigned', 'In Progress')
                  AND Scheduled_Date__c >= :rangeStart
                  AND Scheduled_Date__c < :rangeEnd]) {

            String key = existing.Technician__c + '|'
                + getDateKey(existing.Scheduled_Date__c);
            counts.put(key, getCount(counts, key) + 1);
        }

        return counts;
    }

    private static Boolean hasSkill(Technician__c t, String serviceType) {
        if (String.isBlank(t.Skills__c) || String.isBlank(serviceType)) {
            return false;
        }
        Set<String> skills = new Set<String>(t.Skills__c.split(';'));
        return skills.contains(serviceType);
    }

    private static Integer getCount(Map<String, Integer> counts, String key) {
        return counts.containsKey(key) ? counts.get(key) : 0;
    }

    private static Date toLocalDate(Datetime dt) {
        return Date.newInstance(dt.year(), dt.month(), dt.day());
    }

    private static String getDateKey(Datetime dt) {
        return dt == null ? 'nodate' : String.valueOf(toLocalDate(dt));
    }
}