import json
import logging
import os
from fastapi import APIRouter, Request, HTTPException
from fastapi.responses import JSONResponse, StreamingResponse
from api.models.input_models import ChartFilters
# from services.chat_service import ChatService
# from services.chart_service import ChartService
from services.history_service import HistoryService

router = APIRouter()

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Initialize the history service
history_service = HistoryService()


@router.get("/fetchChartData")
async def fetch_chart_data():
    try:
        chart_service = ChartService()
        response = chart_service.fetch_chart_data()
        return JSONResponse(content=response)
    except Exception as e:
        logger.exception("Error in fetch_chart_data: %s", str(e))
        return JSONResponse(content={"error": "Failed to fetch chart data due to an internal error."}, status_code=500)


@router.post("/fetchChartDataWithFilters")
async def fetch_chart_data_with_filters(chart_filters: ChartFilters):
    try:
        logger.info(f"Received filters: {chart_filters}")
        chart_service = ChartService()
        response = await chart_service.fetch_chart_data_with_filters(chart_filters)
        return JSONResponse(content=response)
    except Exception as e:
        logger.exception("Error in fetch_chart_data_with_filters: %s", str(e))
        return JSONResponse(content={"error": "Failed to fetch chart data due to an internal error."}, status_code=500)


@router.get("/fetchFilterData")
async def fetch_filter_data():
    try:
        chart_service = ChartService()
        response = chart_service.fetch_filter_data()
        return JSONResponse(content=response)
    except Exception as e:
        logger.exception("Error in fetch_filter_data: %s", str(e))
        return JSONResponse(content={"error": "Failed to fetch filter data due to an internal error."}, status_code=500)


@router.post("/chat")
async def conversation(request: Request):
    try:
        # Get the request JSON and last RAG response from the client
        request_json = await request.json()
        last_rag_response = request_json.get("last_rag_response")
        conversation_id = request_json.get("conversation_id")
        logger.info(f"Received last_rag_response: {last_rag_response}")

        query = request_json.get("messages")[-1].get("content")
        is_chart_query = any(
            term in query.lower()
            for term in ["chart", "graph", "visualize", "plot"]
        )
        # chat_service = ChatService()
        # if not is_chart_query:
        #     result = await chat_service.stream_chat_request(request_json, conversation_id, query)
        #     return StreamingResponse(result, media_type="application/json-lines")
        # else:
        #     result = await chat_service.complete_chat_request(query, last_rag_response)
        #     return JSONResponse(content=result)

    except Exception as ex:
        logger.exception("Error in conversation endpoint: %s", str(ex))
        return JSONResponse(content={"error": "An internal error occurred while processing the conversation."}, status_code=500)


@router.get("/layout-config")
async def get_layout_config():
    layout_config_str = os.getenv("REACT_APP_LAYOUT_CONFIG", "")
    if layout_config_str:
        try:
            layout_config_json = json.loads(layout_config_str)  # Parse the string into JSON
            return JSONResponse(content=layout_config_json)    # Return the parsed JSON
        except json.JSONDecodeError as e:
            logger.exception("Failed to parse layout config JSON: %s", str(e))
            return JSONResponse(content={"error": "Invalid layout configuration format."}, status_code=400)
    return JSONResponse(content={"error": "Layout config not found in environment variables"}, status_code=400)


@router.get("/display-chart-default")
async def get_chart_config():
    chart_config = os.getenv("DISPLAY_CHART_DEFAULT", "")
    if chart_config:
        return JSONResponse(content={"isChartDisplayDefault": chart_config})
    return JSONResponse(content={"error": "DISPLAY_CHART_DEFAULT flag not found in environment variables"}, status_code=400)


@router.post("/simple-chat")
async def simple_chat(request: Request):
    """
    Simplified chat endpoint for the frontend Chat component.
    Handles sending a message, getting a response, and saving to history.
    """
    try:
        request_json = await request.json()
        user_id = request_json.get("user_id")
        user_input = request_json.get("user_input")
        
        if not user_id:
            return JSONResponse(content={"error": "user_id is required"}, status_code=400)
        if not user_input:
            return JSONResponse(content={"error": "user_input is required"}, status_code=400)
            
        # Create a conversation or get existing
        conversation_id = request_json.get("conversation_id")
        
        # Format the request for the history service
        history_request = {
            "conversation_id": conversation_id,
            "messages": [{"role": "user", "content": user_input}]
        }
        
        # Get a response using the history service
        chat_response = await history_service.add_conversation(user_id, history_request)
        
        # Extract response data
        assistant_response = chat_response.get("answer", "I couldn't process your request.")
        history_metadata = chat_response.get("history_metadata", {})
        assistant_message = chat_response.get("assistant_message", {})
        
        # Return the assistant's response with history metadata
        return JSONResponse(content={
            "assistant_response": assistant_response,
            "assistant_message": assistant_message,
            "history_metadata": history_metadata,
            "conversation_id": history_metadata.get("id"),  # For backward compatibility
            "success": True
        })
    except HTTPException as he:
        # Handle HTTP exceptions from the service layer
        return JSONResponse(
            content={"error": he.detail, "success": False}, 
            status_code=he.status_code
        )
    except Exception as e:
        logger.exception("Error in simple-chat endpoint: %s", str(e))
        return JSONResponse(
            content={"error": "An internal error occurred while processing your message.", "success": False}, 
            status_code=500
        )

@router.get("/user-history/{user_id}")
async def get_user_history(user_id: str):
    """
    Get the chat history for a specific user.
    Returns all conversations and their messages.
    """
    try:
        if not user_id:
            return JSONResponse(content={"error": "user_id is required"}, status_code=400)
            
        # Get all conversations for the user
        conversations = await history_service.get_conversations(user_id, offset=0, limit=100)
        
        # If no conversations found, return an empty list
        if not isinstance(conversations, list):
            return JSONResponse(content={"conversations": []}, status_code=200)
            
        # Get messages for each conversation
        result = []
        for conversation in conversations:
            conversation_id = conversation.get("id")
            if conversation_id:
                messages = await history_service.get_conversation_messages(user_id, conversation_id)
                result.append({
                    "conversation_id": conversation_id,
                    "title": conversation.get("title", "Untitled"),
                    "created_at": conversation.get("createdAt"),
                    "messages": messages
                })
        
        return JSONResponse(content={"conversations": result}, status_code=200)
    except Exception as e:
        logger.exception("Error in user-history endpoint: %s", str(e))
        return JSONResponse(
            content={"error": "An internal error occurred while retrieving chat history."}, 
            status_code=500
        )

@router.delete("/clear-history/{user_id}")
async def clear_user_history(user_id: str, request: Request):
    """
    Clear all chat history for a specific user.
    """
    try:
        if not user_id:
            return JSONResponse(content={"error": "user_id is required"}, status_code=400)
        
        # Get all conversations for the user
        conversations = await history_service.get_conversations(user_id, offset=0, limit=100)
        
        # If no conversations found, return success
        if not isinstance(conversations, list) or len(conversations) == 0:
            return JSONResponse(content={"message": "No chat history to clear"}, status_code=200)
        
        # Delete each conversation
        for conversation in conversations:
            conversation_id = conversation.get("id")
            if conversation_id:
                await history_service.delete_conversation(user_id, conversation_id)
        
        return JSONResponse(content={"message": "Chat history cleared successfully"}, status_code=200)
    except Exception as e:
        logger.exception("Error in clear-history endpoint: %s", str(e))
        return JSONResponse(
            content={"error": "An internal error occurred while clearing chat history."}, 
            status_code=500
        )

@router.get("/conversations-list/{user_id}")
async def get_conversations_list(user_id: str):
    """
    Get a lightweight list of conversation titles and metadata for a specific user.
    This endpoint is optimized for loading conversation titles without message history.
    """
    try:
        if not user_id:
            return JSONResponse(content={"error": "user_id is required"}, status_code=400)
            
        # Get all conversations for the user
        conversations = await history_service.get_conversations(user_id, offset=0, limit=100)
        
        # If no conversations found, return an empty list
        if not isinstance(conversations, list):
            return JSONResponse(content={"conversations": []}, status_code=200)
            
        # Format conversations for frontend (titles only, no messages)
        result = []
        for conversation in conversations:
            result.append({
                "id": conversation.get("id"),
                "title": conversation.get("title", "Untitled"),
                "date": conversation.get("createdAt"),
                "isNewConversation": False
            })
        
        return JSONResponse(content={"conversations": result}, status_code=200)
    except Exception as e:
        logger.exception("Error in conversations-list endpoint: %s", str(e))
        return JSONResponse(
            content={"error": "An internal error occurred while retrieving conversation list."}, 
            status_code=500
        )

@router.get("/history/read/{user_id}/{conversation_id}")
async def read_conversation_messages(user_id: str, conversation_id: str):
    """
    Get full message history for a specific conversation.
    This endpoint loads all messages from a conversation for the chat interface.
    """
    try:
        if not user_id:
            return JSONResponse(content={"error": "user_id is required"}, status_code=400)
        if not conversation_id:
            return JSONResponse(content={"error": "conversation_id is required"}, status_code=400)
            
        # Get messages for the specific conversation
        messages = await history_service.get_conversation_messages(user_id, conversation_id)
        
        # If no messages found or conversation doesn't exist
        if messages is None:
            return JSONResponse(
                content={"error": "Conversation not found or access denied"}, 
                status_code=404
            )
            
        # Return the messages in the expected format
        return JSONResponse(content={"messages": messages}, status_code=200)
    except Exception as e:
        logger.exception("Error in history/read endpoint: %s", str(e))
        return JSONResponse(
            content={"error": "An internal error occurred while reading conversation messages."}, 
            status_code=500
        )
