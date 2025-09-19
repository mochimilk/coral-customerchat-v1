import { chatService } from './chatService';

/**
 * This adapter converts your existing chatService to provide a streaming interface
 * It simulates streaming by breaking up a full response into smaller chunks
 */
class StreamAdapterService {
  /**
   * Converts a regular Promise-based API response into an AsyncIterable stream
   * This simulates streaming by breaking the text into chunks and yielding them
   * with small delays to create a typing effect
   */
  async *streamResponse(
    userId: string, 
    input: string, 
    history: { role: string; content: string }[]
  ): AsyncIterable<string> {
    try {
      // Get the last conversation ID if it exists in history
      const lastAssistantMessage = history.filter(msg => msg.role === 'assistant').pop();
      const conversationId = lastAssistantMessage ? 
        (lastAssistantMessage as any).conversation_id : 
        undefined;
        
      // Get the full response from the existing API
      const response = await chatService.sendMessage(userId, input, conversationId);
      const fullText = response.assistant_response;
      
      // Store the conversation ID for future use
      const lastMessage = { role: 'assistant', content: fullText, conversation_id: response.conversation_id };
      
      // Simulate streaming by breaking the response into words or small chunks
      // and yielding them with short delays
      const words = fullText.split(' ');
      let currentText = '';
      
      for (const word of words) {
        // Add a small delay between words to simulate typing
        await new Promise(resolve => setTimeout(resolve, 50));
        
        currentText += (currentText ? ' ' : '') + word;
        yield (currentText === fullText) ? currentText : currentText + ' ';
      }
      
      // Once complete, you might want to update your app's state with the final message that includes metadata
      // This happens outside this generator in the component using this service
      return lastMessage;
    } catch (error) {
      console.error('Error in streaming response:', error);
      yield 'Sorry, an error occurred while processing your request.';
    }
  }
}

export const streamAdapter = new StreamAdapterService(); 