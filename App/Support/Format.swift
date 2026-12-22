import Foundation

extension Decimal {
    var money: String {
        formatted(.currency(code: Locale.current.currency?.identifier ?? "USD"))
    }

    var double: Double { NSDecimalNumber(decimal: self).doubleValue }
}
