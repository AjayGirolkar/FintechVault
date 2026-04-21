//
//  PaymentSuccessView.swift
//  ReferenceiOSProject
//
//  Created for FinTrackPro Payment Module
//

import SwiftUI

//struct PaymentSuccessView1: View {
//    let amount: String
//    let paymentMethod: PaymentMethodType
//    let onDismiss: () -> Void
//    
//    @State private var showCheckmark = false
//    @State private var showDetails = false
//    
//    var body: some View {
//        VStack(spacing: 30) {
//            Spacer()
//            
//            successAnimation
//            
//            VStack(spacing: 12) {
//                Text("Payment Successful!")
//                    .font(.title)
//                    .fontWeight(.bold)
//                
//                Text("Your payment of \(amount) has been processed")
//                    .font(.subheadline)
//                    .foregroundColor(.secondary)
//                    .multilineTextAlignment(.center)
//            }
//            .opacity(showDetails ? 1 : 0)
//            .offset(y: showDetails ? 0 : 20)
//            
//            paymentDetailsCard
//            
//            Spacer()
//            
//            doneButton
//        }
//        .padding()
//        .onAppear {
//            withAnimation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.1)) {
//                showCheckmark = true
//            }
//            withAnimation(.easeOut(duration: 0.5).delay(0.4)) {
//                showDetails = true
//            }
//        }
//    }
//    
//    // MARK: - Success Animation
//    
//    private var successAnimation: some View {
//        ZStack {
//            Circle()
//                .fill(Color.green.opacity(0.1))
//                .frame(width: 120, height: 120)
//                .scaleEffect(showCheckmark ? 1 : 0.5)
//            
//            Circle()
//                .fill(Color.green.opacity(0.2))
//                .frame(width: 100, height: 100)
//                .scaleEffect(showCheckmark ? 1 : 0.5)
//            
//            Circle()
//                .fill(Color.green)
//                .frame(width: 80, height: 80)
//                .scaleEffect(showCheckmark ? 1 : 0.5)
//            
//            Image(systemName: "checkmark")
//                .font(.system(size: 40, weight: .bold))
//                .foregroundColor(.white)
//                .scaleEffect(showCheckmark ? 1 : 0)
//        }
//    }
//    
//    // MARK: - Payment Details Card
//    
//    private var paymentDetailsCard: some View {
//        VStack(spacing: 16) {
//            detailRow(label: "Amount Paid", value: amount)
//            
//            Divider()
//            
//            detailRow(label: "Payment Method", value: paymentMethod.rawValue)
//            
//            Divider()
//            
//            detailRow(label: "Transaction ID", value: generateTransactionId())
//            
//            Divider()
//            
//            detailRow(label: "Date & Time", value: formattedDateTime())
//        }
//        .padding()
//        .background(Color(.systemBackground))
//        .cornerRadius(16)
//        .shadow(color: .black.opacity(0.05), radius: 10, y: 5)
//        .opacity(showDetails ? 1 : 0)
//        .offset(y: showDetails ? 0 : 20)
//    }
//    
//    private func detailRow(label: String, value: String) -> some View {
//        HStack {
//            Text(label)
//                .font(.subheadline)
//                .foregroundColor(.secondary)
//            Spacer()
//            Text(value)
//                .font(.subheadline)
//                .fontWeight(.medium)
//        }
//    }
//    
//    // MARK: - Done Button
//    
//    private var doneButton: some View {
//        Button {
//            onDismiss()
//        } label: {
//            Text("Done")
//                .fontWeight(.semibold)
//                .frame(maxWidth: .infinity)
//                .padding()
//                .background(Color.green)
//                .foregroundColor(.white)
//                .cornerRadius(12)
//        }
//        .opacity(showDetails ? 1 : 0)
//    }
//    
//    // MARK: - Helpers
//    
//    private func generateTransactionId() -> String {
//        let chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
//        return String((0..<12).map { _ in chars.randomElement()! })
//    }
//    
//    private func formattedDateTime() -> String {
//        let formatter = DateFormatter()
//        formatter.dateFormat = "MMM dd, yyyy • hh:mm a"
//        return formatter.string(from: Date())
//    }
//}

//#Preview {
//    PaymentSuccessView1(
//        amount: "₹1,299.00",
//        paymentMethod: .upi,
//        onDismiss: {}
//    )
//}
