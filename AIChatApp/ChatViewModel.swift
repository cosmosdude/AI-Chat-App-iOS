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
    var isUser = true
    var isProcessing: Bool = false
}

struct ChatStatus: Identifiable {
    let id: String = UUID().uuidString
    var status: String = ""
    var content: String = ""
    var progress: Double?
}

class ChatViewModel: ObservableObject {
    
    @Published private(set) var isFetchingModels = false
    @Published private(set) var modelName: String = ""
    @Published private(set) var isProcessing = false
    private(set) var statuses = [ChatStatus]()
    
    private var selectedModel: AIModel?
    private(set) var models = [AIModel]()
    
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
        
        streamer?.cancel()
        
        withAnimation {
            statuses = []
            isProcessing = false
            messages = []
        }
        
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
        /*
         chat.start
         model_load.start
         model_load.progress
         model_load.end
         prompt_processing.start
         prompt_processing.progress
         prompt_processing.end
         reasoning.start
         reasoning.delta
         reasoning.end
         tool_call.start
         tool_call.arguments
         tool_call.success
         tool_call.failure
         message.start
         message.delta
         message.end
         error
         chat.end
         */
        if let event = data.event {
            if event.event.starts(with: "model_load") {
                let index = statuses.count - 1
                guard index < statuses.count else { return }
                switch event.event {
                case "model_load.start":
                    statuses.append(
                        ChatStatus(status: "Model Load", content: "Started", progress: 0)
                    )
                case "model_load.progress":
                    let progress = event.data["progress"] as? Double ?? 0
                    statuses[index].content = "Loading ..."
                    statuses[index].progress = progress
                case "model_load.end":
                    statuses[index].content = "Model loaded"
                    statuses[index].progress = 1
                    update(force: true)
                default: ()
                }
                update()
            }
            else if event.event.starts(with: "prompt_processing") {
                let index = statuses.count - 1
                guard index < statuses.count else { return }
                switch event.event {
                case "prompt_processing.start":
                    statuses.append(
                        ChatStatus(status: "Prompt Processing", content: "Started", progress: 0)
                    )
                case "prompt_processing.progress":
                    let progress = event.data["progress"] as? Double ?? 0
                    statuses[index].content = "Processing ..."
                    statuses[index].progress = progress
                case "prompt_processing.end":
                    statuses[index].content = "Finished"
                    statuses[index].progress = 1
                    update(force: true)
                default: ()
                }
                update()
            }
            else if event.event.starts(with: "reasoning") {
                let index = statuses.count - 1
                guard index < statuses.count else { return }
                
                switch event.event {
                case "reasoning.start":
                    statuses.append(
                        ChatStatus(status: "Thinking", content: "")
                    )
                case "reasoning.delta":
                    let content = event.data["content"] as? String ?? ""
                    statuses[index].content += content
                case "reasoning.end":
                    update(force: true)
                    statuses[index].progress = 1
                default: ()
                }
                update()
            }
            else if event.event.starts(with: "message.") {
                let index = messages.count - 1
                guard index < messages.count else { return }
                
                switch event.event {
                case "message.start":
                    statuses = []
                    update(force: true)
                case "message.end":
                    update(force: true)
                default:
                    let content = event.data["content"] as? String ?? ""
                    messages[index].content += content
                    update()
                }
            } else if event.event == "chat.end" {
                previousConversationId = (event.data["result"] as? [String: Any])?["response_id"] as? String
                update(force: true)
                isProcessing = false
            }
            print(event.data)
        } else {
            let index = messages.count - 1
            guard index < messages.count else { return }
            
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
