//
//  ProfileView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 04/12/2026.
//


import SwiftUI

struct ProfileView: View {
    var body: some View {
        VStack(spacing: 15) {

            Image(systemName: "person.crop.circle")
                .font(.system(size: 45))
                .foregroundColor(.teal)

            Text("Profile")
                .font(.title)
                .fontWeight(.bold)

            Text("Coming Soon")
                .font(.subheadline)
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
    }
}

#Preview {
    ProfileView()
}
