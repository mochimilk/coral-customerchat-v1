# Services

Services in the Coral UI Components library are responsible for handling data fetching, state management, and business logic separate from UI components. They provide a clean separation of concerns and make components more reusable.

## Overview

The `services` directory contains modular service classes/objects that encapsulate related functionality:

- `chatService.ts`: Handles chat-related functionality like sending messages and managing conversation history

These services:
- Abstract API calls and data transformations
- Provide a consistent interface for components
- Handle error states and loading logic
- Can be mocked for testing or development

## Using Existing Services

### Chat Service

The `chatService` provides methods for interacting with the chat backend:

```typescript
import { chatService } from './chatService';

// Send a message
async function handleSend(userId, message) {
  try {
    const response = await chatService.sendMessage(userId, message);
    console.log('Response:', response.assistant_response);
    // Handle the response...
  } catch (error) {
    console.error('Error sending message:', error);
    // Handle the error...
  }
}

// Load chat history
async function loadHistory(userId) {
  try {
    const messages = await chatService.getUserHistory(userId);
    // Process history...
  } catch (error) {
    console.error('Error loading history:', error);
    // Handle the error...
  }
}

// Clear chat history
async function clearHistory(userId) {
  try {
    await chatService.clearChatHistory(userId);
    // Update UI after clearing...
  } catch (error) {
    console.error('Error clearing history:', error);
    // Handle the error...
  }
}
```

#### API Reference

The `chatService` exposes these methods:

| Method | Parameters | Return Type | Description |
|--------|------------|-------------|-------------|
| `sendMessage` | userId: string, userInput: string, conversationId?: string | Promise<SendMessageResponse> | Sends a message to the chat API |
| `getUserHistory` | userId: string | Promise<ChatMessage[]> | Retrieves chat history for a user |
| `clearChatHistory` | userId: string | Promise<void> | Clears chat history for a user |

## Creating New Services

Follow these steps to create a new service:

### Step 1: Define Interfaces

First, define the interfaces for your data models and API responses:

```typescript
// Example itemService.ts
import axios from 'axios';

// Data interfaces
export interface Item {
  id: string;
  name: string;
  description?: string;
  category: string;
  createdAt: string;
}

// Response interfaces
interface GetItemsResponse {
  items: Item[];
  totalCount: number;
}

interface CreateItemResponse {
  item: Item;
  success: boolean;
}
```

### Step 2: Create the Service Class/Object

Create a class or object to encapsulate your service logic:

```typescript
class ItemService {
  private apiBaseUrl: string;

  constructor() {
    // Get API URL from environment or fallback to default
    this.apiBaseUrl = import.meta.env.VITE_API_BASE_URL || window.APP_API_BASE_URL || '/api';
  }

  /**
   * Get all items or filter by category
   */
  async getItems(category?: string): Promise<Item[]> {
    try {
      const url = category 
        ? `${this.apiBaseUrl}/items?category=${encodeURIComponent(category)}`
        : `${this.apiBaseUrl}/items`;
        
      const response = await axios.get<GetItemsResponse>(url);
      return response.data.items;
    } catch (error) {
      console.error('Error fetching items:', error);
      throw new Error('Failed to fetch items');
    }
  }

  /**
   * Get a single item by ID
   */
  async getItemById(id: string): Promise<Item> {
    try {
      const response = await axios.get<Item>(`${this.apiBaseUrl}/items/${id}`);
      return response.data;
    } catch (error) {
      console.error(`Error fetching item ${id}:`, error);
      throw new Error('Failed to fetch item details');
    }
  }

  /**
   * Create a new item
   */
  async createItem(item: Omit<Item, 'id' | 'createdAt'>): Promise<Item> {
    try {
      const response = await axios.post<CreateItemResponse>(`${this.apiBaseUrl}/items`, item);
      return response.data.item;
    } catch (error) {
      console.error('Error creating item:', error);
      throw new Error('Failed to create item');
    }
  }

  /**
   * Delete an item
   */
  async deleteItem(id: string): Promise<boolean> {
    try {
      await axios.delete(`${this.apiBaseUrl}/items/${id}`);
      return true;
    } catch (error) {
      console.error(`Error deleting item ${id}:`, error);
      throw new Error('Failed to delete item');
    }
  }
}

// Export a singleton instance
export const itemService = new ItemService();
```

### Step 3: Create Mock Implementation (Optional)

For development without a backend, you can create a mock implementation:

```typescript
class MockItemService {
  private items: Item[] = [
    { 
      id: '1', 
      name: 'Item One', 
      description: 'This is the first item', 
      category: 'Category A',
      createdAt: new Date().toISOString()
    },
    { 
      id: '2', 
      name: 'Item Two', 
      description: 'This is the second item', 
      category: 'Category B',
      createdAt: new Date().toISOString()
    },
    // Add more mock items...
  ];

  async getItems(category?: string): Promise<Item[]> {
    // Simulate network delay
    await new Promise(resolve => setTimeout(resolve, 500));
    
    if (category) {
      return this.items.filter(item => item.category === category);
    }
    return [...this.items];
  }

  async getItemById(id: string): Promise<Item> {
    await new Promise(resolve => setTimeout(resolve, 300));
    
    const item = this.items.find(item => item.id === id);
    if (!item) {
      throw new Error(`Item with ID ${id} not found`);
    }
    return {...item};
  }

  async createItem(item: Omit<Item, 'id' | 'createdAt'>): Promise<Item> {
    await new Promise(resolve => setTimeout(resolve, 700));
    
    const newItem: Item = {
      ...item,
      id: Date.now().toString(),
      createdAt: new Date().toISOString()
    };
    
    this.items.push(newItem);
    return {...newItem};
  }

  async deleteItem(id: string): Promise<boolean> {
    await new Promise(resolve => setTimeout(resolve, 400));
    
    const initialLength = this.items.length;
    this.items = this.items.filter(item => item.id !== id);
    
    return this.items.length !== initialLength;
  }
}

// Choose which implementation to export based on environment
// For example, based on a feature flag or environment variable:
const useMock = import.meta.env.VITE_USE_MOCK_SERVICES === 'true';

export const itemService = useMock 
  ? new MockItemService() 
  : new ItemService();
```

## Integrating Services with Components

### 1. Using Services in Function Components (Hooks)

```jsx
import { useState, useEffect } from 'react';
import { itemService } from '../../services/itemService';

function ItemList({ category }) {
  const [items, setItems] = useState([]);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState(null);

  useEffect(() => {
    let isMounted = true;
    
    const loadItems = async () => {
      setIsLoading(true);
      try {
        const data = await itemService.getItems(category);
        if (isMounted) {
          setItems(data);
          setError(null);
        }
      } catch (err) {
        if (isMounted) {
          setError('Failed to load items');
          console.error(err);
        }
      } finally {
        if (isMounted) {
          setIsLoading(false);
        }
      }
    };
    
    loadItems();
    
    return () => {
      isMounted = false;
    };
  }, [category]);

  // Render component...
}
```

### 2. Using Services with Event Bus

Services can work together with the Event Bus for cross-component communication:

```jsx
import { useEffect } from 'react';
import { itemService } from '../../services/itemService';
import eventBus from '../eventbus';

function ItemManager() {
  useEffect(() => {
    // Handle item selection events from other components
    const handleItemSelected = async (itemId) => {
      try {
        const itemDetails = await itemService.getItemById(itemId);
        // Broadcast the full details to other components
        eventBus.emit('itemDetailsLoaded', itemDetails);
      } catch (error) {
        eventBus.emit('error', 'Failed to load item details');
      }
    };
    
    eventBus.on('itemSelected', handleItemSelected);
    
    return () => {
      eventBus.off('itemSelected', handleItemSelected);
    };
  }, []);

  return null; // This component doesn't render anything
}
```

## Best Practices

1. **Error Handling**: Always include try/catch blocks in service methods
2. **Type Safety**: Use TypeScript interfaces for all service inputs and outputs
3. **Separation of Concerns**: Keep services focused on a specific domain or feature
4. **Singleton Pattern**: Export a single instance of each service
5. **Environment Awareness**: Support different backends based on environment
6. **Mock Implementations**: Provide mock implementations for development
7. **Cancellation**: Support cancelling requests when components unmount
8. **Authentication**: Handle auth tokens and refreshing as needed
9. **Caching**: Implement caching for frequently accessed data
10. **Consistent API**: Maintain a consistent method signature pattern 