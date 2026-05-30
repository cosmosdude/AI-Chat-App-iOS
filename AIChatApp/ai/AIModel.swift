//
//  AIModel.swift
//  AIChatApp
//
//  Created by Thwin Htoo Aung on 29/5/26.
//

import Foundation

// MARK: - Top Level Structure
struct AIModelContainer: Codable {
    let models: [AIModel]
}

// MARK: - Model Structure (The main object in the array)
struct AIModel: Codable {
    let type: String // e.g., "llm", "embedding"
    let publisher: String
    let key: String
    let display_name: String
    let architecture: String?
    let quantization: Quantization
    let size_bytes: Int // Using Int, assuming the number fits within standard 32/64-bit integer range
    let params_string: String? // Optional because one model has null for this field
    let loaded_instances: [LoadedInstance]
    let max_context_length: Int
    let format: String
    let capabilities: Capabilities?
    let description: String? // Optional because it can be null
    
    // Fields specific to LLM models (optional)
    let variants: [String]? // Optional, as the embedding model doesn't have this
    let selected_variant: String? // Optional, as the embedding model doesn't have this

    // Custom coding keys are used here to map JSON snake_case to Swift camelCase properties
    private enum CodingKeys: String, CodingKey {
        case type
        case publisher
        case key
        case display_name
        case architecture
        case quantization
        case size_bytes
        case params_string
        case loaded_instances
        case max_context_length
        case format
        case capabilities
        case description
        case variants // Specific to LLM models
        case selected_variant // Specific to LLM models
    }
}

// MARK: - Nested Structures

struct Quantization: Codable {
    let name: String
    let bits_per_weight: Int
}

struct LoadedInstance: Codable {
    let id: String
    let config: InstanceConfig
}

struct InstanceConfig: Codable {
    let context_length: Int
    let eval_batch_size: Int
    let parallel: Int
    let flash_attention: Bool
    let offload_kv_cache_to_gpu: Bool
}

// Capabilities can be complex because it might contain a nested 'reasoning' object,
// or just be simple key-value pairs (like the other two models).
struct Capabilities: Codable {
    let vision: Bool
    let trained_for_tool_use: Bool
    
    // Reasoning is optional because not all models have it
    let reasoning: Reasoning?

    private enum CodingKeys: String, CodingKey {
        case vision
        case trained_for_tool_use
        case reasoning
    }
}

struct Reasoning: Codable {
    let allowed_options: [String]
    let default_value: String // Renamed from 'default' to avoid conflict with Swift keywords if needed, but 'default' is fine too.
    
    private enum CodingKeys: String, CodingKey {
        case allowed_options
        case default_value = "default"
    }
}
