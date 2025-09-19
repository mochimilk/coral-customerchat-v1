// Type definitions for the Coral UI Components app

export interface ChatMessage {
  id: string;
  role: 'user' | 'assistant';
  content: string;
  date?: string;
  feedback?: string;
  context?: any;
  citations?: Citation[];
  contentType?: string;
}

export interface Citation {
  content: string;
  url: string;
  title: string;
}

export interface Conversation {
  id: string;
  title: string;
  date: string;
  updatedAt?: string;
  messages: ChatMessage[];
}

export interface ConversationRequest {
  messages: ChatMessage[];
  id?: string;
  last_rag_response?: string;
}

export interface AppConfig {
  name?: string;
  description?: string;
  features?: {
    chatHistory?: boolean;
    charts?: boolean;
    search?: boolean;
  };
}

export interface ChartConfigItem {
  id: string;
  title: string;
  type: string;
  data?: any;
  options?: any;
}

export interface CosmosDBHealth {
  cosmosDB: boolean;
  status: CosmosDBStatus | string;
}

export enum CosmosDBStatus {
  Working = "Working",
  NotWorking = "NotWorking", 
  NotConfigured = "NotConfigured",
  InvalidCredentials = "InvalidCredentials"
}

export interface UserInfo {
  access_token: string;
  expires_on: string;
  id_token: string;
  provider_name: string;
  user_claims: any[];
  user_id: string;
} 