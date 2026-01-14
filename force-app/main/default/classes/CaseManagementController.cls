public with sharing class CaseManagementController {
    public class Request {
        @InvocableVariable(required=true)
        public List<String> caseNumbers;
    }

    @InvocableMethod(label='Get Case Statuses by Case Numbers' description='Returns statuses for the provided Case Numbers in the same order, including not-found messages.')
    public static List<String> getCaseStatuses(List<Request> requests) {
        List<String> results = new List<String>();
        try {
            if (requests == null || requests.isEmpty()) {
                return new List<String>{ 'No input provided.' };
            }
            // Consolidate all requested case numbers (trim and dedupe)
            Set<String> allNums = new Set<String>();
            List<String> orderedInputs = new List<String>();
            for (Request r : requests) {
                if (r == null || r.caseNumbers == null || r.caseNumbers.isEmpty()) continue;
                for (String n : r.caseNumbers) {
                    if (n == null) continue;
                    String trimmed = n.trim();
                    orderedInputs.add(trimmed);
                    allNums.add(trimmed);
                }
            }
            if (orderedInputs.isEmpty()) {
                return new List<String>{ 'No case numbers provided.' };
            }

            // Query cases by CaseNumber
            Map<String, Case> byNumber = new Map<String, Case>();
            for (Case c : [
                SELECT Id, CaseNumber, Status
                FROM Case
                WHERE CaseNumber IN :allNums
            ]) {
                byNumber.put(c.CaseNumber, c);
            }

            // Build result messages aligned to input order
            for (String num : orderedInputs) {
                if (String.isBlank(num)) {
                    results.add('Empty case number provided.');
                    continue;
                }
                Case c = byNumber.get(num);
                if (c == null) {
                    results.add('Case ' + num + ' not found.');
                } else {
                    results.add('Case ' + num + ' status: ' + c.Status);
                }
            }
        } catch (Exception e) {
            results.clear();
            results.add('Error retrieving case statuses: ' + e.getMessage());
        }
        return results;
    }
}