Phase 1: Create the API Service Layer
Define chatService.ts:
Create a new file: src/frontend/App/services/chatService.ts.
This service will act as an intermediary between your Chat.tsx component and the backend API.
It will use axios (or fetch) for making HTTP requests to http://localhost:8000.
Key methods to implement:
getHistory(userId: string): Fetches the chat history for a given user from the /history/{userId} GET endpoint.
postMessage(userId: string, userInput: string, currentMessages: { role: string; content: string }[]): Sends the user's input to a backend endpoint (e.g., /api/chat or a specific endpoint on your history router that processes the message and returns the AI response). This method should return the assistant's response.
Note: The backend endpoint for sending a message and getting an AI response needs to be clarified. The existing history_router in app.py is for managing history storage. We might need to assume a new endpoint or adjust an existing one for generating the AI response. For now, let's assume an endpoint like /api/generate_response or similar exists or will be created on the backend that takes the user message and potentially the context, and returns the AI's reply. The saveMessage aspect will then be handled either by this endpoint or by a subsequent call in Chat.tsx.
saveFullHistory(userId: string, messages: { role: string; content: string }[]): Saves the entire current chat history (or a new message pair) to the /history/{userId}/messages POST endpoint. This might be better handled by the backend after a message is processed, or Chat.tsx can call this after receiving an AI response.
clearChatHistory(userId: string): Clears the chat history for a given user via the /history/{userId} DELETE endpoint.
Data Structures: Define interfaces for ChatMessage (role, content) and ChatHistory (list of messages, conversationId if applicable) within this service file.
Phase 2: Integrate chatService into Chat.tsx
Import and Utilize chatService:
Modify src/frontend/App/modules/Chat.tsx.
Import the newly created chatService.
Adapt Prop Structure:
The existing props onSendMessage, onSaveMessage, onLoadHistory, onClearHistory were designed for a more generic backend interface. We will now adapt the component to use the chatService directly.
The Chat component will primarily need the userId prop.
Refactor Data Fetching and Actions:
Load History:
In the useEffect hook currently calling onLoadHistory, replace it with a call to chatService.getHistory(userId).
Update state (messages, loading, error) based on the service call's outcome.
Send Message:
The sendMessage function will be overhauled:
Set isTyping to true.
Add the user's message to the local messages state immediately for UI responsiveness.
Call chatService.postMessage(userId, input, updatedMessages) to send the user's input to the backend and get the assistant's response.
Once the assistant's response is received:
Add the assistant's message to the local messages state.
Call chatService.saveFullHistory(userId, newHistory) to persist the updated conversation (user message + assistant message) to the backend. Alternatively, if the backend endpoint used in postMessage already saves the history, this separate call might not be needed.
Handle any errors from the service call, updating the UI with an error message.
Set isTyping to false.
Clear Chat:
The clearChat function will call chatService.clearChatHistory(userId).
On success, clear the local messages state.
Handle errors appropriately.
State Management:
Continue using useState for messages, input, isTyping, loading, error.
Ensure loading state is managed for initial history load and during message sending/response waiting.
Ensure error state is set with meaningful messages for display in the UI.
UI Enhancements (Error/Loading):
Review existing loading/error UI. If it's just console.error, enhance it to display messages to the user (e.g., using Fluent UI's MessageBar).
Consider a loading indicator specifically when isTyping is true (e.g., a small spinner near the input or a "Copilot is typing..." message).
Phase 3: Update App.tsx
Simplify Chat Component Invocation:
In src/frontend/App/App.tsx, modify how the Chat component is used.
The primary prop will be userId. Remove onSendMessage, onSaveMessage, onLoadHistory, onClearHistory props as their functionality will be internalized within Chat.tsx using chatService.
Ensure the apiUrl and other direct API-related props are removed from App.tsx's Chat invocation, as chatService will manage the base URL.
Address the linter error regarding apiUrl by removing it from the props passed to Chat.
Key Files for Modification:
src/frontend/App/modules/Chat.tsx: Major refactoring to integrate chatService.
src/frontend/App/App.tsx: Update props passed to the Chat component.
New File: src/frontend/App/services/chatService.ts
This plan focuses on leveraging your existing Chat.tsx structure while centralizing API interactions in a dedicated service, which should make the component cleaner and more maintainable.