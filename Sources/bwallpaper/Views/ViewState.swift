import SwiftUI
import Combine

@MainActor
public final class ViewState<Value>: ObservableObject {
    @Published public var value: Value

    public init(_ initialValue: Value) {
        self.value = initialValue
    }
}
