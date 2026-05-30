//
//  ChatEventStreamer.swift
//  AIChatApp
//
//  Created by Thwin Htoo Aung on 29/5/26.
//

import Foundation
import Combine

struct ChatEvent {
    var event: String = ""
    var data: [String: Any] = [:]
}

struct ChatEventOrCompletion {
    var event: ChatEvent?
    var error: Error?
    init(event: ChatEvent? = nil, error: Error? = nil) {
        self.event = event
        self.error = error
    }
}

struct ChatError: Error, LocalizedError {
    var errorDescription: String?
    var localizedDescription: String { errorDescription ?? "Unknown error" }
}

class ChatEventStreamer {
    
    private let url = URL(string: "http://192.168.100.237:1234/api/v1/chat")!
    private let key: String
    private let previousConversationId: String?
    let input: String
    var error: Error?
    
    var eventsSubject: AnyPublisher<ChatEventOrCompletion, Never> { events.eraseToAnyPublisher() }
    
    private var task: Task<Void, Error>?
    
    private var events = PassthroughSubject<ChatEventOrCompletion, Never>()

    private let session = URLSession(configuration: .ephemeral)
    
    init(aiModelKey: String, previousConversationId: String?, input: String) {
        self.key = aiModelKey
        self.previousConversationId = previousConversationId
        self.input = input
    }
    
    deinit {
        task?.cancel()
    }
    
    func start() {
        error = nil
        guard task == nil else { return }
        
        var request = URLRequest(url: url)
        
        let body: [String: Any] = [
            "model": key,
            "input": input,
            "previous_response_id": previousConversationId as Any,
            "stream": true
        ]
        
        task = Task { [weak self, session] in
            do {
                let bodyData = try JSONSerialization.data(withJSONObject: body)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = bodyData
                
                let (bytes, _) = try await session.bytes(for: request)
                print("Request ok")
                
                var event: String = ""
                
                for try await line in bytes.lines {
                    print(line)
                    if line.hasPrefix("event:") {
                        event = line.replacingOccurrences(of: "event: ", with: "")
                    } else if line.hasPrefix("data:") {
                        let data = line.replacingOccurrences(of: "data: ", with: "")
                        let dataObject = try? JSONSerialization.jsonObject(with: Data(data.utf8), options: []) as? [String: Any]
                        self?.events.send(.init(event: ChatEvent(
                            event: event, data: dataObject ?? [:]
                        )))
                        
                        if event == "chat.end" {
                            self?.events.send(.init())
                        }
                    } else {
                        let json = try? JSONSerialization.jsonObject(with: Data(line.utf8), options: []) as? [String: Any]
                        let error = json?["error"] as? [String: Any]
                        let message = error?["message"] as? String ?? ""
                        
                        let chatError = ChatError(errorDescription: message)
                        
                        self?.error = chatError
                        self?.events.send(.init(error: chatError))
                    }
                }
                
            } catch {
                self?.error = error
                self?.events.send(.init(error: error))
            }
            self?.task?.cancel()
        }
    }
    
    func cancel() {
        task?.cancel()
    }
}
