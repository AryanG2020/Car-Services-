public with sharing class CarsByMilageController {
    public class Request {
        @InvocableVariable(required=true)
        public List<Decimal> maxMilageList; // expects a single value [maxMilage]; Flow friendly as a collection
    }

    @InvocableMethod(label='Get Cars By Maximum Milage' description='Returns cars whose Milage__c (Text or Number) is below the provided maximum milage. Unparsable milage values are skipped and summarized.')
    public static List<String> getCarsByMilage(List<Request> requests) {
        List<String> messages = new List<String>();
        try {
            if (requests == null || requests.isEmpty()) {
                return new List<String>{ 'No input provided.' };
            }

            // Consolidate max across all requests
            Decimal globalMax;
            Boolean hasAny = false;
            for (Request r : requests) {
                if (r == null || r.maxMilageList == null || r.maxMilageList.isEmpty()) continue;
                // Accept only first entry if more than one provided in a single element
                Decimal maxVal = r.maxMilageList[0];
                if (maxVal == null) {
                    messages.add('Max milage value cannot be null.');
                    continue;
                }
                hasAny = true;
                globalMax = (globalMax == null) ? maxVal : Math.max(globalMax, maxVal);
            }
            if (!hasAny) {
                if (messages.isEmpty()) {
                    messages.add('No valid maximum milage provided.');
                }
                return messages;
            }

            // Query all cars with any Milage__c value and filter in Apex because Milage__c may be Text
            List<Car__c> candidates = [
                SELECT Name, Milage__c
                FROM Car__c
                WHERE Milage__c != null
                ORDER BY Name
            ];

            Integer skipped = 0;
            List<String> matched = new List<String>();
            for (Car__c car : candidates) {
                String raw = String.valueOf(car.Milage__c);
                if (String.isBlank(raw)) {
                    skipped++;
                    continue;
                }
                // Normalize textual milage: strip non-numeric except dot and minus, and remove common commas/spaces
                String normalized = normalizeNumberString(raw);
                try {
                    Decimal miles = Decimal.valueOf(normalized);
                    // Treat negative or unrealistic values as skip
                    if (miles < 0) {
                        skipped++;
                        continue;
                    }
                    if (miles <= globalMax) {
                        matched.add(car.Name + ' - ' + miles.setScale(0).format() + ' mi');
                    }
                } catch (Exception ex) {
                    // Could not parse mileage
                    skipped++;
                }
            }

            if (matched.isEmpty()) {
                messages.add('No cars found with milage at or below ' + globalMax.setScale(0).format() + ' mi.');
            } else {
                messages.addAll(matched);
            }
            if (skipped > 0) {
                messages.add('Note: ' + skipped + ' record(s) skipped due to missing or unparsable Milage__c values.');
            }
        } catch (Exception e) {
            messages.clear();
            messages.add('Error retrieving cars by milage: ' + e.getMessage());
        }
        return messages;
    }

    // Helper to normalize possible textual mileage like "12,345 mi" or "12 345" or "12k"
    private static String normalizeNumberString(String input) {
        String s = input.trim().toLowerCase();
        // Handle shorthand like "12k" or "12.3k"
        if (s.endsWith('k')) {
            String base = s.substring(0, s.length()-1);
            base = base.replaceAll('[^0-9\\.-]', '');
            if (base == '' || base == '-' || base == '.' || base == '-.') return '0';
            try {
                Decimal d = Decimal.valueOf(base);
                return String.valueOf(d * 1000);
            } catch (Exception ex) {
                return '0';
            }
        }
        // Remove any characters except digits, dot, minus
        s = s.replaceAll('[^0-9\\.-]', '');
        if (s == '' || s == '-' || s == '.' || s == '-.') return '0';
        // Remove leading zeros that might cause parse issues like "00012"
        // Keep at least one zero
        if (s.startsWith('0') && s.length() > 1) {
            // but only strip if not a decimal like "0.5"
            if (!s.startsWith('0.')) {
                while (s.length() > 1 && s.startsWith('0') && !s.startsWith('0.')) {
                    s = s.substring(1);
                }
            }
        }
        return s;
    }
}