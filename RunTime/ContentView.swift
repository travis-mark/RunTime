//
//  ContentView.swift
//  RunTime
//
//  Created by Travis Luckenbaugh on 9/1/25.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    var hkm = HealthKitManager()

    var body: some View {
        VStack {
            Text("Steps: \(hkm.stepCount)")
            Text("HR: \(hkm.heartRate)")
        }.onAppear {
            Task {
                await hkm.fetchTodaysSteps()
                await hkm.fetchLatestHeartRate()
            }
        }
    }
}

#Preview {
    ContentView()
}
