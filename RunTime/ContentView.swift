//
//  ContentView.swift
//  RunTime
//
//  Created by Travis Luckenbaugh on 9/1/25.
//

import SwiftUI
import SwiftData
import HealthKit

struct ContentView: View {
    var hkm = HealthKitManager()

    var body: some View {
        ScrollView {
            VStack {
                Text("Steps: \(hkm.stepCount)")
                Text("HR: \(hkm.heartRate)")
                ForEach(hkm.workouts.indices, id: \.self) { index in
                    HStack {
                        if let distance = hkm.workouts[index].totalDistance {
                            Text(formatDistance(distance))
                                .frame(width: 80, alignment: .leading)
                        } else {
                            Text("--")
                                .frame(width: 80, alignment: .leading)
                        }
                        Text(formatDuration(hkm.workouts[index].duration))
                            .frame(width: 80, alignment: .leading)
                        Spacer()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }.onAppear {
            Task {
                await hkm.fetchTodaysSteps()
                await hkm.fetchLatestHeartRate()
                await hkm.fetchWorkoutsFromPast9Weeks()
            }
        }
        
    }
}

func formatDistance(_ distance: HKQuantity) -> String {
    let miles = distance.doubleValue(for: .mile())
    return String(format: "%.2f mi", miles)
}

func formatDuration(_ duration: TimeInterval) -> String {
    let formatter = DateComponentsFormatter()
    formatter.allowedUnits = [.hour, .minute]
    formatter.unitsStyle = .abbreviated
    return formatter.string(from: duration) ?? "--:--"
}
