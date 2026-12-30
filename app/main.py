import os

import boto3
from botocore.exceptions import ClientError
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

# Settings come from environment variables, so the same code runs locally and on EKS
AWS_REGION = os.getenv("AWS_REGION", "us-east-1")
MODEL_ID = os.getenv("BEDROCK_MODEL_ID", "amazon.nova-micro-v1:0")

app = FastAPI(title="bedrock-api")

# One Bedrock client, reused for every request. "bedrock-runtime" = the API that runs models.
bedrock = boto3.client("bedrock-runtime", region_name=AWS_REGION)


class ChatRequest(BaseModel):
    prompt: str = Field(min_length=1, max_length=4000)  # reject empty or huge prompts
    max_tokens: int = Field(default=300, ge=1, le=2048)


@app.get("/healthz")
def healthz():
    # Kubernetes will call this to check the app is alive
    return {"status": "ok"}


@app.post("/v1/chat")
def chat(req: ChatRequest):
    try:
        # Converse API: the same request format works for every Bedrock model
        resp = bedrock.converse(
            modelId=MODEL_ID,
            messages=[{"role": "user", "content": [{"text": req.prompt}]}],
            inferenceConfig={"maxTokens": req.max_tokens},
        )
    except ClientError as err:
        code = err.response["Error"]["Code"]
        message = err.response["Error"].get("Message", "")
        print(f"Bedrock error {code}: {message}")  # shows in the uvicorn terminal
        status = {
            "ValidationException": 400,
            "AccessDeniedException": 403,
            "ThrottlingException": 429,
        }.get(code, 502)
        raise HTTPException(status_code=status, detail=f"Bedrock error: {code}: {message}")

    text = resp["output"]["message"]["content"][0]["text"]
    usage = resp["usage"]
    return {
        "model_id": MODEL_ID,
        "output": text,
        "input_tokens": usage["inputTokens"],
        "output_tokens": usage["outputTokens"],
    }