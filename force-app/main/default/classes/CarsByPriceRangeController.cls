public with sharing class CarsByPriceRangeController {
    public class Request {
        @InvocableVariable(required=true)
        public List<Decimal> priceRange; // expects [minPrice, maxPrice]
    }

    @InvocableMethod(label='Get Cars By Price Range' description='Returns car names and prices within the provided price range [min, max]. Includes validation and user-friendly messages.')
    public static List<String> getCarsByPriceRange(List<Request> requests) {
        List<String> messages = new List<String>();
        try {
            if (requests == null || requests.isEmpty()) {
                return new List<String>{ 'No input provided.' };
            }

            // Consolidate min/max across all requests (handle multiple cards in Flow)
            Decimal globalMin;
            Decimal globalMax;
            Boolean hasAny = false;
            for (Request r : requests) {
                if (r == null || r.priceRange == null || r.priceRange.isEmpty()) {
                    continue;
                }
                if (r.priceRange.size() != 2) {
                    messages.add('Invalid price range provided. Expect exactly two values: [minPrice, maxPrice].');
                    continue;
                }
                Decimal minP = r.priceRange[0];
                Decimal maxP = r.priceRange[1];
                if (minP == null || maxP == null) {
                    messages.add('Price range values cannot be null.');
                    continue;
                }
                if (minP > maxP) {
                    messages.add('Invalid range: minPrice must be less than or equal to maxPrice.');
                    continue;
                }
                hasAny = true;
                globalMin = (globalMin == null) ? minP : Math.min(globalMin, minP);
                globalMax = (globalMax == null) ? maxP : Math.max(globalMax, maxP);
            }

            if (!hasAny) {
                if (messages.isEmpty()) {
                    messages.add('No valid price ranges provided.');
                }
                return messages;
            }

            // Query cars within consolidated range
            List<Car__c> cars = [
                SELECT Name, Price__c
                FROM Car__c
                WHERE Price__c != null AND Price__c >= :globalMin AND Price__c <= :globalMax
                ORDER BY Price__c, Name
            ];

            if (cars.isEmpty()) {
                messages.add('No cars found in price range $' + formatCurrency(globalMin) + ' - $' + formatCurrency(globalMax) + '.');
                return messages;
            }

            for (Car__c car : cars) {
                messages.add(car.Name + ' - $' + formatCurrency(car.Price__c));
            }
        } catch (Exception e) {
            messages.clear();
            messages.add('Error retrieving cars by price range: ' + e.getMessage());
        }
        return messages;
    }

    private static String formatCurrency(Decimal amount) {
        if (amount == null) return '0.00';
        return amount.setScale(2).format();
    }
}