//
//  ChatViewModel.swift
//  AIChatApp
//
//  Created by Thwin Htoo Aung on 29/5/26.
//

import Foundation
import Combine
import SwiftUI

struct ChatMessage: Identifiable {
    
    var id: String = UUID().uuidString
    var content: String = ""
    var error: String? = nil
    var status: String? = nil
    var isUser = true
    var isProcessing: Bool = false
}

class ChatViewModel: ObservableObject {
    
    @Published private(set) var isFetchingModels = false
    @Published private(set) var modelName: String = ""
    @Published private(set) var isProcessing = false
    
    private var selectedModel: AIModel?
    private var models = [AIModel]()
    
    private(set) var messages: [ChatMessage] = []
    
    private var cancellables = Set<AnyCancellable>()
    
    private let session = URLSession(configuration: .ephemeral)
    
    private var streamer: ChatEventStreamer?
    private var previousConversationId: String?
    private var lastUpdate: Date = Date(timeIntervalSince1970: 0)
    
    @MainActor
    func fetchModels() async {
        guard let url = URL(string: "http://127.0.0.1:1234/api/v1/models")
        else { return }
        
        isFetchingModels = true
        do {
            let (data, _) = try await session.data(from: url)
            models = try JSONDecoder().decode(AIModelContainer.self, from: data).models
            if selectedModel == nil, let model = models.first {
                selectModel(model)
            }
        } catch {
            print("error", error)
        }
        isFetchingModels = false
    }
    
    func selectModel(_ aiModel: AIModel) {
        selectedModel = aiModel
        modelName = aiModel.display_name
    }
    
    func restart() {
        
    }
    
    func send(_ message: String) {
        objectWillChange.send()
        // there must not be active streamer.
        guard streamer == nil else { return }
        // add message
        // Initialize newMessage with nil error to ensure it has a value before the do block starts.
        let userMessage = ChatMessage(content: message, isUser: true)
        let chatMessage = ChatMessage(isUser: false, isProcessing: true)
        
        withAnimation {
            messages.append(userMessage)
            messages.append(chatMessage)
        }
        sendStreamingRequest(message)
        update(force: true)
    }
    
    func cancel() {
        streamer?.cancel()
    }
    
    private func sendStreamingRequest(_ input: String) {
        guard let selectedModel else { return }
        let streamer = ChatEventStreamer(
            aiModelKey: selectedModel.key,
            previousConversationId: previousConversationId,
            input: input
        )
        self.streamer = streamer
        isProcessing = true
        streamer.eventsSubject
            .receive(on: DispatchQueue.main)
            .sink(receiveValue: { [weak self] data in
                self?.handle(data)
            })
            .store(in: &cancellables)

        streamer.start()
    }
    
    private func handle(_ data: ChatEventOrCompletion) {
        let index = messages.count - 1
        if let event = data.event {
            if event.event == "message.delta" {
                let content = event.data["content"] as? String ?? ""
                messages[index].content += content
                update()
            } else if event.event == "chat.end" {
                previousConversationId = (event.data["result"] as? [String: Any])?["response_id"] as? String
                update(force: true)
                isProcessing = false
            }
            print(event.data)
        } else {
            messages[index].isProcessing = false
            isProcessing = false
            if let error = data.error {
                messages[index].error = error.localizedDescription
            }
            streamer = nil
            update(force: true)
        }
    }
    
    private func update(force: Bool = false) {
        if force || Date().timeIntervalSince(lastUpdate) > 0.25 {
            lastUpdate = Date()
            withAnimation {
                objectWillChange.send()
            }
        }
    }
    
}
