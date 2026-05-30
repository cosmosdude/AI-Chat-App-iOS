//
//  ContentView.swift
//  AIChatApp
//
//  Created by Thwin Htoo Aung on 29/5/26.
//

import SwiftUI

struct ContentView: View {
    
    @StateObject
    private var viewModel: ChatViewModel = .init()
    
    @State private var text: String = ""
    
    var body: some View {
        VStack {
            
            topBar()
            
            ScrollView {
                LazyVStack {
                    ForEach(viewModel.messages) { message in
                        chatMessage(message)
                    }
                }
                .padding(20)
            }
            
            HStack {
                TextField(text: $text) {
                    Text("Type something")
                }
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background {
                    Capsule()
                        .fill(Color.gray.opacity(0.25))
                }
                .onSubmit {
                    sendMessage()
                }
                
                
                if viewModel.isProcessing {
                    Button {
                        viewModel.cancel()
                    } label: {
                        Image(
                            systemName: "square.fill"
                        )
                        .foregroundStyle(Color.white)
                        .fontWeight(.bold)
                        .frame(width: 24, height: 24)
                        .frame(width: 38, height: 38)
                        .background {
                            Circle()
                                .fill(Color.blue)
                        }
                    }
                } else {
                    Button {
                        sendMessage()
                    } label: {
                        Image(
                            systemName: "arrow.up"
                        )
                        .foregroundStyle(Color.white)
                        .fontWeight(.bold)
                        .frame(width: 24, height: 24)
                        .frame(width: 38, height: 38)
                        .background {
                            Circle()
                                .fill(Color.blue)
                        }
                    }
                }
                
                
            }
            .padding(20)
            .background {
                Color.white
                    .ignoresSafeArea()
            }
        }
        .task {
            await viewModel.fetchModels()
        }
    }
    
    private func sendMessage() {
        viewModel.send(text)
        withAnimation {
            text = ""
        }
    }
    
    private func topBar() -> some View {
        HStack {
            Button { } label: {
                HStack {
                    if viewModel.isFetchingModels {
                        ProgressView()
                    } else {
                        Text(viewModel.modelName)
                        Image(systemName: "chevron.down")
                    }
                }
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .foregroundStyle(Color.gray)
                .background {
                    Capsule()
                        .fill(Color.gray.opacity(0.25))
                }
            }
            
            Spacer()
            
            Button {} label: {
                Image(systemName: "square.and.pencil")
                    .foregroundStyle(Color.gray)
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 44)
    }
    
    func chatMessage(_ message: ChatMessage) -> some View {
        HStack {
            if message.isUser {
                Spacer(minLength: 50)
            }
            VStack(alignment: .leading) {
                Text(
                    (try? AttributedString(markdown: message.content))
                    ??
                    AttributedString(message.content)
                )
                .font(.caption2)
                
                if let error = message.error {
                    Text(error)
                        .font(.caption.bold())
                        .foregroundStyle(Color.red)
                }
                
                if message.isProcessing {
                    ProgressView()
                }
            }
            .padding(8)
            .background {
                if message.isUser {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.gray.opacity(0.25))
                }
            }
            
            if !message.isUser {
                Spacer(minLength: 50)
            }
        }
    }
    
}

#Preview {
    ContentView()
}
