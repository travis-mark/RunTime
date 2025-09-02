//
//  HealthKitManager.swift
//  RunTime
//
//  Created by Travis Luckenbaugh on 9/1/25.
//

import HealthKit
import SwiftUI

@Observable @MainActor class HealthKitManager {
    private let healthStore = HKHealthStore()
    
    // Published properties for UI binding
    var stepCount: Double = 0
    var heartRate: Double = 0
    var workouts: [HKWorkout] = []
    var isAuthorized = false
    var isLoading = false
    var errorMessage: String?
    
    nonisolated func isHealthKitAvailable() -> Bool {
        return HKHealthStore.isHealthDataAvailable()
    }
    
    func requestAuthorization() async {
        guard isHealthKitAvailable() else {
            errorMessage = "HealthKit not available on this device"
            return
        }
        
        let readTypes: Set<HKObjectType> = [
            HKObjectType.quantityType(forIdentifier: .stepCount)!,
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.workoutType()
        ]
        let shareTypes: Set<HKSampleType> = []
        
        do {
            try await healthStore.requestAuthorization(toShare: shareTypes, read: readTypes)
            isAuthorized = true
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func fetchTodaysSteps() async {
        guard let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return }
        
        if !isAuthorized {
            await requestAuthorization()
            if !isAuthorized { return }
        }
        
        isLoading = true
        
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: endOfDay, options: .strictStartDate)
        
        await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                Task { @MainActor in
                    self.isLoading = false
                    
                    if let error = error {
                        self.errorMessage = error.localizedDescription
                        continuation.resume()
                        return
                    }
                    
                    guard let result = result, let sum = result.sumQuantity() else {
                        self.stepCount = 0
                        continuation.resume()
                        return
                    }
                    
                    self.stepCount = sum.doubleValue(for: HKUnit.count())
                    continuation.resume()
                }
            }
            
            healthStore.execute(query)
        }
    }
    
    func fetchLatestHeartRate() async {
        guard let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return }
        
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        
        await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: heartRateType,
                predicate: nil,
                limit: 1,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in
                Task { @MainActor in
                    if let error = error {
                        self.errorMessage = error.localizedDescription
                        continuation.resume()
                        return
                    }
                    
                    guard let sample = samples?.first as? HKQuantitySample else {
                        self.heartRate = 0
                        continuation.resume()
                        return
                    }
                    
                    self.heartRate = sample.quantity.doubleValue(for: HKUnit(from: "count/min"))
                    continuation.resume()
                }
            }
            
            healthStore.execute(query)
        }
    }
    
    func fetchWorkoutsFromPast9Weeks() async {
            isLoading = true
            
            let calendar = Calendar.current
            let endDate = Date()
            let startDate = calendar.date(byAdding: .weekOfYear, value: -9, to: endDate)!
            
            let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)
            let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            
            await withCheckedContinuation { continuation in
                let query = HKSampleQuery(
                    sampleType: HKObjectType.workoutType(),
                    predicate: predicate,
                    limit: HKObjectQueryNoLimit,
                    sortDescriptors: [sortDescriptor]
                ) { _, samples, error in
                    Task { @MainActor in
                        self.isLoading = false
                        
                        if let error = error {
                            self.errorMessage = error.localizedDescription
                            continuation.resume()
                            return
                        }
                        
                        self.workouts = samples as? [HKWorkout] ?? []
                        continuation.resume()
                    }
                }
                
                healthStore.execute(query)
            }
        }
}
