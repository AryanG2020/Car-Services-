public with sharing class CarsByStateController {
    public class Request {
        // Accept either "state" or legacy "states" (singular string), to be Flow/Process Builder friendly.
        // Many existing Flows may still map to "states".
        @InvocableVariable(required=false)
        public String state;
        @InvocableVariable(required=false)
        public String states;
    }

    @InvocableMethod(label='Get Cars By State' description='Returns car names and prices for the given list of states. Includes user-friendly messages for empty input or no results.')
    public static List<String> getCarsByState(List<Request> requests) {
        List<String> messages = new List<String>();
        try {
            if (requests == null || requests.isEmpty()) {
                return new List<String>{ 'No input provided.' };
            }

            Set<String> stateSet = new Set<String>();
            List<String> orderedStates = new List<String>();
            for (Request r : requests) {
                if (r == null) continue;
                // Pull from state if present, otherwise fallback to states (legacy field name).
                String combined = !String.isBlank(r.state) ? r.state : r.states;
                if (String.isBlank(combined)) continue;
                // Support comma/semicolon separated values
                for (String token : combined.split('[,;]')) {
                    if (token == null) continue;
                    String st = token.trim();
                    if (String.isBlank(st)) continue;
                    orderedStates.add(st);
                    stateSet.add(st);
                }
            }
            if (orderedStates.isEmpty()) {
                return new List<String>{ 'No states provided.' };
            }

            // Query all cars matching any of the requested states
            Map<String, List<Car__c>> carsByState = new Map<String, List<Car__c>>();
            // Build a case-insensitive lookup to avoid mismatches from differing capitalization/whitespace
            Map<String, List<Car__c>> carsByStateLower = new Map<String, List<Car__c>>();
            for (Car__c car : [
                SELECT Name, Price__c, State__c
                FROM Car__c
                WHERE State__c IN :stateSet
                ORDER BY State__c, Name
            ]) {
                String st = String.valueOf(car.State__c);
                String keyLower = st == null ? '' : st.trim().toLowerCase();
                if (!carsByState.containsKey(st)) {
                    carsByState.put(st, new List<Car__c>());
                }
                if (!carsByStateLower.containsKey(keyLower)) {
                    carsByStateLower.put(keyLower, new List<Car__c>());
                }
                carsByState.get(st).add(car);
                carsByStateLower.get(keyLower).add(car);
            }

            // Build messages grouped by each requested state (respect input order).
            // If the same state appears multiple times in input, only output results once per unique state
            // while still preserving the original input order for different states.
            Set<String> emitted = new Set<String>();
            for (String st : orderedStates) {
                if (String.isBlank(st)) {
                    messages.add('Empty state provided.');
                    continue;
                }
                String inputState = st.trim();
                String lowerKey = inputState.toLowerCase();
                if (emitted.contains(lowerKey)) {
                    // Skip duplicate state from input to avoid repeating the same list
                    continue;
                }
                emitted.add(lowerKey);

                // First try exact match on original value, then fallback to case-insensitive map
                List<Car__c> listForState = carsByState.get(inputState);
                if ((listForState == null || listForState.isEmpty()) && carsByStateLower.containsKey(lowerKey)) {
                    listForState = carsByStateLower.get(lowerKey);
                }

                if (listForState == null || listForState.isEmpty()) {
                    messages.add('No cars found for state: ' + inputState);
                } else {
                    // Output all cars for this state
                    for (Car__c car : listForState) {
                        messages.add(inputState + ': ' + car.Name + ' - $' + formatCurrency(car.Price__c));
                    }
                }
            }
        } catch (Exception e) {
            messages.clear();
            messages.add('Error retrieving cars by state: ' + e.getMessage());
        }
        return messages;
    }

    private static String formatCurrency(Decimal amount) {
        if (amount == null) return '0.00';
        return amount.setScale(2).format();
    }
}