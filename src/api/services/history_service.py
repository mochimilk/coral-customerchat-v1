import logging
import uuid
from typing import Optional
from fastapi import HTTPException, status
from openai import AsyncAzureOpenAI
from common.config.config import Config
from common.database.cosmosdb_service import CosmosConversationClient
from azure.identity.aio import DefaultAzureCredential, get_bearer_token_provider
from helpers.chat_helper import complete_chat_request
from datetime import datetime

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


class HistoryService:
    def __init__(self):
        config = Config()

        self.use_chat_history_enabled = config.use_chat_history_enabled
        self.azure_cosmosdb_database = config.azure_cosmosdb_database
        self.azure_cosmosdb_account = config.azure_cosmosdb_account
        self.azure_cosmosdb_conversations_container = config.azure_cosmosdb_conversations_container
        self.azure_cosmosdb_enable_feedback = config.azure_cosmosdb_enable_feedback
        self.chat_history_enabled = (
            self.use_chat_history_enabled
            and self.azure_cosmosdb_account
            and self.azure_cosmosdb_database
            and self.azure_cosmosdb_conversations_container
        )

        self.azure_openai_endpoint = config.azure_openai_endpoint
        self.azure_openai_api_key = config.azure_openai_api_key
        self.azure_openai_api_version = config.azure_openai_api_version
        self.azure_openai_deployment_name = config.azure_openai_deployment_model
        self.azure_openai_resource = config.azure_openai_resource

    def init_cosmosdb_client(self):
        if not self.chat_history_enabled:
            logger.debug("CosmosDB is not enabled in configuration")
            return None

        try:
            cosmos_endpoint = f"https://{self.azure_cosmosdb_account}.documents.azure.com:443/"

            return CosmosConversationClient(
                cosmosdb_endpoint=cosmos_endpoint,
                credential=DefaultAzureCredential(),
                database_name=self.azure_cosmosdb_database,
                container_name=self.azure_cosmosdb_conversations_container,
                enable_message_feedback=self.azure_cosmosdb_enable_feedback,
            )
        except Exception:
            logger.exception("Failed to initialize CosmosDB client")
            raise

    def init_openai_client(self):
        user_agent = "GitHubSampleWebApp/AsyncAzureOpenAI/1.0.0"

        try:
            if not self.azure_openai_endpoint and not self.azure_openai_resource:
                raise ValueError(
                    "AZURE_OPENAI_ENDPOINT or AZURE_OPENAI_RESOURCE is required")

            endpoint = self.azure_openai_endpoint or f"https://{self.azure_openai_resource}.openai.azure.com/"
            api_key = self.azure_openai_api_key
            ad_token_provider = None

            if not api_key:
                logger.debug("Using Azure AD authentication for OpenAI")
                ad_token_provider = get_bearer_token_provider(
                    DefaultAzureCredential(), "https://cognitiveservices.azure.com/.default")

            if not self.azure_openai_deployment_name:
                raise ValueError("AZURE_OPENAI_MODEL is required")

            return AsyncAzureOpenAI(
                api_version=self.azure_openai_api_version,
                api_key=api_key,
                azure_ad_token_provider=ad_token_provider,
                default_headers={"x-ms-useragent": user_agent},
                azure_endpoint=endpoint,
            )
        except Exception:
            logger.exception("Failed to initialize Azure OpenAI client")
            raise

    async def generate_title(self, conversation_messages):
        title_prompt = (
            "Summarize the conversation so far into a 4-word or less title. "
            "Do not use any quotation marks or punctuation. "
            "Do not include any other commentary or description."
        )

        messages = [{"role": msg["role"], "content": msg["content"]}
                    for msg in conversation_messages if msg["role"] == "user"]
        messages.append({"role": "user", "content": title_prompt})

        try:
            azure_openai_client = self.init_openai_client()
            response = await azure_openai_client.chat.completions.create(
                model=self.azure_openai_deployment_name,
                messages=messages,
                temperature=1,
                max_tokens=64,
            )
            return response.choices[0].message.content
        except Exception:
            logger.error("Error generating title")
            return messages[-2]["content"]

    async def add_conversation(self, user_id: str, request_json: dict):
        try:
            conversation_id = request_json.get("conversation_id")
            messages = request_json.get("messages", [])

            # Add debug logging to see what we're receiving
            logger.info(f"[DEBUG] add_conversation called with user_id: {user_id}")
            logger.info(f"[DEBUG] conversation_id received: {repr(conversation_id)} (type: {type(conversation_id)})")
            logger.info(f"[DEBUG] messages count: {len(messages) if messages else 0}")

            # Validate messages early (before any other processing)
            if not messages or not messages[-1] or messages[-1]["role"] != "user":
                logger.error("[DEBUG] Invalid messages: No user message found")
                raise ValueError("No user message found")

            history_metadata = {}

            # If chat history is disabled, bypass Cosmos DB operations
            if not self.chat_history_enabled:
                logger.info("[DEBUG] Chat history disabled, using fallback mode")
                if not conversation_id:
                    conversation_id = str(uuid.uuid4())
                    history_metadata["id"] = conversation_id
                    history_metadata["title"] = "New Chat"
                    history_metadata["date"] = datetime.utcnow().isoformat()
                    history_metadata["isNewConversation"] = True
                else:
                    history_metadata["id"] = conversation_id
                    history_metadata["isNewConversation"] = False
                
                request_body = {
                    "messages": messages, 
                    "history_metadata": history_metadata
                }
                # Get AI response
                ai_response = await complete_chat_request(request_body)
                return ai_response

            # make sure cosmos is configured
            cosmos_conversation_client = self.init_cosmosdb_client()
            if not cosmos_conversation_client:
                logger.error("[DEBUG] CosmosDB client initialization failed")
                raise ValueError("CosmosDB is not configured or unavailable")

            # Validate messages (redundant but kept for clarity)
            if not messages or not messages[-1] or messages[-1]["role"] != "user":
                logger.error("[DEBUG] Invalid messages: No user message found (second check)")
                raise ValueError("No user message found")

            user_message = messages[-1]
            current_conversation_id = None
            is_new_conversation = False

            # Handle existing conversation
            if conversation_id:
                logger.info(f"[DEBUG] Attempting to find existing conversation with ID: {repr(conversation_id)}")
                
                # Check if conversation_id looks like a UUID (proper ID)
                try:
                    uuid.UUID(str(conversation_id))
                    logger.info(f"[DEBUG] conversation_id appears to be a valid UUID")
                except ValueError:
                    logger.error(f"[DEBUG] conversation_id '{conversation_id}' is NOT a valid UUID - this might be a title instead of an ID")
                    raise HTTPException(
                        status_code=status.HTTP_400_BAD_REQUEST,
                        detail=f"Invalid conversation ID format: '{conversation_id}'. Make sure you're sending the conversation ID (UUID), not the title."
                    )
                
                # Validate that the conversation exists and belongs to the user
                conversation = await cosmos_conversation_client.get_conversation(user_id, conversation_id)
                if not conversation:
                    logger.error(f"[DEBUG] Conversation with ID '{conversation_id}' not found in database")
                    raise HTTPException(
                        status_code=status.HTTP_404_NOT_FOUND,
                        detail=f"Conversation with ID '{conversation_id}' not found or access denied."
                    )
                    
                logger.info(f"[DEBUG] Found existing conversation: {conversation.get('title', 'No title')}")
                current_conversation_id = conversation_id
                history_metadata["id"] = current_conversation_id
                history_metadata["title"] = conversation.get("title", "Untitled")
                history_metadata["date"] = conversation.get("createdAt")
                history_metadata["isNewConversation"] = False
            else:
                # Create new conversation
                logger.info("[DEBUG] Creating new conversation")
                title = await self.generate_title(messages)
                logger.info(f"[DEBUG] Generated title: {title}")
                conversation_id = str(uuid.uuid4())
                conversation_dict = await cosmos_conversation_client.create_conversation(
                    user_id=user_id, 
                    conversation_id=conversation_id, 
                    title=title
                )
                current_conversation_id = conversation_dict["id"]
                is_new_conversation = True
                history_metadata["id"] = current_conversation_id
                history_metadata["title"] = title
                history_metadata["date"] = conversation_dict["createdAt"]
                history_metadata["isNewConversation"] = True
                logger.info(f"[DEBUG] New conversation created with ID: {current_conversation_id}")

            # Save user message to conversation history
            user_message_result = await cosmos_conversation_client.create_message(
                uuid=str(uuid.uuid4()),
                conversation_id=current_conversation_id,
                user_id=user_id,
                input_message=user_message
            )
            
            logger.info(f"[DEBUG] User message save result: {user_message_result}")
            if user_message_result == "Conversation not found":
                logger.error(f"[DEBUG] Failed to save user message: Conversation {current_conversation_id} not found in database")
                raise ValueError(f"Failed to save user message: Conversation {current_conversation_id} not found")

            # Get all messages for the conversation to provide context to AI
            if is_new_conversation:
                # For new conversations, just use the current messages
                context_messages = messages
                logger.info(f"[DEBUG] Using current messages for new conversation (count: {len(messages)})")
            else:
                # For existing conversations, get full message history
                logger.info(f"[DEBUG] Loading existing conversation messages for context")
                conversation_messages = await cosmos_conversation_client.get_messages(user_id, current_conversation_id)
                logger.info(f"[DEBUG] Loaded {len(conversation_messages) if conversation_messages else 0} existing messages")
                # Convert cosmos messages to chat format and add the new user message
                context_messages = []
                for msg in conversation_messages:
                    # Handle both string and object content formats from CosmosDB
                    content = msg["content"]
                    if isinstance(content, dict):
                        # If content is an object, extract the actual content string
                        content = content.get("content", str(content))
                    elif not isinstance(content, str):
                        # If content is neither string nor dict, convert to string
                        content = str(content)
                    
                    context_messages.append({
                        "role": msg["role"],
                        "content": content
                    })
                    logger.debug(f"[DEBUG] Added message - Role: {msg['role']}, Content length: {len(content)}")
                
                # Add the new user message if it's not already included
                if not context_messages or context_messages[-1]["content"] != user_message["content"]:
                    context_messages.append(user_message)

            # Prepare request for AI
            request_body = {
                "messages": context_messages,
                "history_metadata": history_metadata
            }

            # Get AI response
            logger.info(f"[DEBUG] Sending {len(context_messages)} messages to AI for processing")
            ai_response = await complete_chat_request(request_body)
            logger.info(f"[DEBUG] Received AI response")
            
            # Check if AI response contains an error
            if "error" in ai_response:
                logger.error(f"[DEBUG] AI response contains error: {ai_response['error']}")
                ai_content = f"I encountered an error while processing your request: {ai_response['error']}"
            else:
                # Extract AI message content
                ai_content = ai_response.get("answer", "I couldn't process your request.")
            
            logger.info(f"[DEBUG] AI response content length: {len(ai_content) if ai_content else 0}")
            
            # Create assistant message object
            assistant_message = {
                "id": str(uuid.uuid4()),
                "role": "assistant",
                "content": ai_content,
                "createdAt": datetime.utcnow().isoformat()
            }

            # Save assistant message to conversation history
            assistant_message_result = await cosmos_conversation_client.create_message(
                uuid=assistant_message["id"],
                conversation_id=current_conversation_id,
                user_id=user_id,
                input_message=assistant_message
            )
            
            logger.info(f"[DEBUG] Assistant message save result: {assistant_message_result}")
            if assistant_message_result == "Conversation not found":
                logger.error(f"[DEBUG] Failed to save assistant message: Conversation {current_conversation_id} not found in database")
                raise ValueError(f"Failed to save assistant message: Conversation {current_conversation_id} not found")

            logger.info(f"[DEBUG] Successfully processed conversation {current_conversation_id}")
            # Return response with AI message and history metadata
            return {
                "id": ai_response.get("id", str(uuid.uuid4())),
                "model": ai_response.get("model", "azure-openai"),
                "created": ai_response.get("created", int(datetime.utcnow().timestamp())),
                "answer": ai_content,
                "assistant_message": assistant_message,
                "history_metadata": history_metadata
            }

        except HTTPException:
            # Re-raise HTTP exceptions as-is
            raise
        except Exception as e:
            logger.exception("Error in add_conversation")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=f"Failed to process conversation: {str(e)}"
            )

    async def update_conversation(self, user_id: str, request_json: dict):
        conversation_id = request_json.get("conversation_id")
        messages = request_json.get("messages", [])
        if not conversation_id:
            raise ValueError("No conversation_id found")
        cosmos_conversation_client = self.init_cosmosdb_client()
        # Retrieve or create conversation
        conversation = await cosmos_conversation_client.get_conversation(user_id, conversation_id)
        if not conversation:
            title = await self.generate_title(messages)
            conversation = await cosmos_conversation_client.create_conversation(
                user_id=user_id, conversation_id=conversation_id, title=title
            )
            conversation_id = conversation["id"]

        # Format the incoming message object in the "chat/completions" messages format then write it to the
        # conversation history in cosmos
        messages = request_json["messages"]
        if len(messages) > 0 and messages[0]["role"] == "user":
            user_message = next(
                (
                    message
                    for message in reversed(messages)
                    if message["role"] == "user"
                ),
                None,
            )
            createdMessageValue = await cosmos_conversation_client.create_message(
                uuid=str(uuid.uuid4()),
                conversation_id=conversation_id,
                user_id=user_id,
                input_message=user_message,
            )
            if createdMessageValue == "Conversation not found":
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Conversation not found")
        else:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="User message not found")

        # Format the incoming message object in the "chat/completions" messages format
        # then write it to the conversation history in cosmos
        messages = request_json["messages"]
        if len(messages) > 0 and messages[-1]["role"] == "assistant":
            if len(messages) > 1 and messages[-2].get("role", None) == "tool":
                # write the tool message first
                await cosmos_conversation_client.create_message(
                    uuid=str(uuid.uuid4()),
                    conversation_id=conversation_id,
                    user_id=user_id,
                    input_message=messages[-2],
                )
            # write the assistant message
            await cosmos_conversation_client.create_message(
                uuid=messages[-1]["id"],
                conversation_id=conversation_id,
                user_id=user_id,
                input_message=messages[-1],
            )
        else:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No assistant message found")
        await cosmos_conversation_client.cosmosdb_client.close()
        return {
            "id": conversation["id"],
            "title": conversation["title"],
            "updatedAt": conversation.get("updatedAt")}

    async def rename_conversation(self, user_id: str, conversation_id, title):
        if not conversation_id:
            raise ValueError("No conversation_id found")

        cosmos_conversation_client = self.init_cosmosdb_client()
        conversation = await cosmos_conversation_client.get_conversation(user_id, conversation_id)

        if not conversation:
            raise HTTPException(
                status_code=404,
                detail=f"Conversation {conversation_id} was not found. It either does not exist or the logged-in user does not have access to it.")

        conversation["title"] = title
        updated_conversation = await cosmos_conversation_client.upsert_conversation(
            conversation
        )

        return updated_conversation

    async def update_message_feedback(
            self,
            user_id: str,
            message_id: str,
            message_feedback: str) -> Optional[dict]:
        try:
            logger.info(
                f"Updating feedback for message_id: {message_id} by user: {user_id}")
            cosmos_conversation_client = self.init_cosmosdb_client()
            updated_message = await cosmos_conversation_client.update_message_feedback(user_id, message_id, message_feedback)

            if updated_message:
                logger.info(
                    f"Successfully updated message_id: {message_id} with feedback: {message_feedback}")
                return updated_message
            else:
                logger.warning(f"Message ID {message_id} not found or access denied")
                return None
        except Exception:
            logger.exception(
                f"Error updating message feedback for message_id: {message_id}")
            raise

    async def delete_conversation(self, user_id: str, conversation_id: str) -> bool:
        """
        Deletes a conversation and its messages from the database if the user has access.

        Args:
            user_id (str): The ID of the authenticated user.
            conversation_id (str): The ID of the conversation to delete.

        Returns:
            bool: True if the conversation was deleted successfully, False otherwise.
        """
        try:
            cosmos_conversation_client = self.init_cosmosdb_client()

            # Fetch conversation to ensure it exists and belongs to the user
            conversation = await cosmos_conversation_client.get_conversation(user_id, conversation_id)

            if not conversation:
                logger.warning(f"Conversation {conversation_id} not found.")
                return False

            if conversation["userId"] != user_id:
                logger.warning(
                    f"User {user_id} does not have permission to delete {conversation_id}.")
                return False

            # Delete associated messages first (if applicable)
            await cosmos_conversation_client.delete_messages(conversation_id, user_id)

            # Delete the conversation itself
            await cosmos_conversation_client.delete_conversation(user_id, conversation_id)

            logger.info(f"Successfully deleted conversation {conversation_id}.")
            return True

        except Exception as e:
            logger.exception(f"Error deleting conversation {conversation_id}: {e}")
            return False

    async def get_conversations(self, user_id: str, offset: int, limit: int):
        """
        Retrieves a list of conversations for a given user.

        Args:
            user_id (str): The ID of the authenticated user.

        Returns:
            list: A list of conversation objects or an empty list if none exist.
        """
        try:
            cosmos_conversation_client = self.init_cosmosdb_client()
            if not cosmos_conversation_client:
                raise ValueError("CosmosDB is not configured or unavailable")

            conversations = await cosmos_conversation_client.get_conversations(user_id, offset=offset, limit=limit)

            return conversations or []
        except Exception:
            logger.exception(f"Error retrieving conversations for user {user_id}")
            return []

    async def get_messages(self, user_id: str, conversation_id: str):
        """
        Retrieves all messages for a given conversation ID if the user has access.

        Args:
            user_id (str): The ID of the authenticated user.
            conversation_id (str): The ID of the conversation.

        Returns:
            list: A list of messages in the conversation.
        """
        try:
            cosmos_conversation_client = self.init_cosmosdb_client()
            if not cosmos_conversation_client:
                raise ValueError("CosmosDB is not configured or unavailable")

            # Fetch conversation to ensure it exists and belongs to the user
            conversation = await cosmos_conversation_client.get_conversation(user_id, conversation_id)
            if not conversation:
                logger.warning(f"Conversation {conversation_id} not found.")
                return []

            # Fetch messages associated with the conversation
            messages = await cosmos_conversation_client.get_messages(conversation_id)
            return messages

        except Exception as e:
            logger.exception(
                f"Error retrieving messages for conversation {conversation_id}: {e}")
            return []

    async def get_conversation_messages(self, user_id: str, conversation_id: str):
        """
        Retrieves a single conversation and its messages for a given user.

        Args:
            user_id (str): The ID of the authenticated user.
            conversation_id (str): The ID of the conversation to retrieve.

        Returns:
            dict: The conversation object with messages or None if not found.
        """
        try:
            cosmos_conversation_client = self.init_cosmosdb_client()
            if not cosmos_conversation_client:
                raise ValueError("CosmosDB is not configured or unavailable")

            # Fetch the conversation details
            conversation = await cosmos_conversation_client.get_conversation(user_id, conversation_id)
            if not conversation:
                logger.warning(
                    f"Conversation {conversation_id} not found for user {user_id}.")
                return None

            # Get messages related to the conversation
            conversation_messages = await cosmos_conversation_client.get_messages(user_id, conversation_id)

            # Format messages for the frontend
            messages = [
                {
                    "id": msg["id"],
                    "role": msg["role"],
                    "content": msg["content"],
                    "createdAt": msg["createdAt"],
                    "feedback": msg.get("feedback"),
                }
                for msg in conversation_messages
            ]

            return messages
        except Exception:
            logger.exception(
                f"Error retrieving conversation {conversation_id} for user {user_id}")
            return None

    async def clear_messages(self, user_id: str, conversation_id: str) -> bool:
        """
        Clears all messages in a conversation while keeping the conversation itself.

        Args:
            user_id (str): The ID of the authenticated user.
            conversation_id (str): The ID of the conversation.

        Returns:
            bool: True if messages were cleared successfully, False otherwise.
        """
        try:
            cosmos_conversation_client = self.init_cosmosdb_client()
            if not cosmos_conversation_client:
                raise ValueError("CosmosDB is not configured or unavailable")

            # Ensure the conversation exists and belongs to the user
            conversation = await cosmos_conversation_client.get_conversation(conversation_id)
            if not conversation:
                logger.warning(f"Conversation {conversation_id} not found.")
                return False

            if conversation["user_id"] != user_id:
                logger.warning(
                    f"User {user_id} does not have permission to clear messages in {conversation_id}.")
                return False

            # Delete all messages associated with the conversation
            await cosmos_conversation_client.delete_messages(conversation_id, user_id)

            logger.info(
                f"Successfully cleared messages in conversation {conversation_id}.")
            return True

        except Exception as e:
            logger.exception(
                f"Error clearing messages for conversation {conversation_id}: {e}")
            return False

    async def ensure_cosmos(self):
        """
        Retrieves a list of conversations for a given user.

        Args:
            user_id (str): The ID of the authenticated user.

        Returns:
            list: A list of conversation objects or an empty list if none exist.
        """
        try:
            cosmos_conversation_client = self.init_cosmosdb_client()
            success, err = await cosmos_conversation_client.ensure()
            return success, err
        except Exception as e:
            logger.exception(f"Error ensuring CosmosDB configuration: {e}")
            return False, str(e)
