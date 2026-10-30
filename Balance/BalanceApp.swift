//
//  BalanceApp.swift
//  Balance
//
//  Created by Lakshan Suresh on 10/30/26.
//

import SwiftUI
import CoreData

@main
struct BalanceApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
