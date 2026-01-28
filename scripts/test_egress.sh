#!/bin/bash
# Test LiveKit Egress recording
# Usage: ./scripts/test_egress.sh

set -e

LIVEKIT_URL="http://localhost:7880"
API_KEY="devkey"
API_SECRET="secret"
ROOM_NAME="test-egress-$(date +%s)"

echo "=== Test Egress Recording ==="
echo "Room: $ROOM_NAME"
echo ""

# Configure CLI
export LIVEKIT_URL
export LIVEKIT_API_KEY=$API_KEY
export LIVEKIT_API_SECRET=$API_SECRET

# 1. Create room
echo "1. Creating room..."
lk room create $ROOM_NAME > /dev/null

# 2. Start a demo publisher in background
echo "2. Starting demo publisher (audio+video)..."
lk room join $ROOM_NAME --identity test-bot --publish-demo > /dev/null 2>&1 &
PUBLISHER_PID=$!
sleep 3

# 3. Create egress request JSON
REQUEST_JSON=$(cat <<EOF
{
  "room_name": "$ROOM_NAME",
  "audio_only": true,
  "file": {
    "file_type": "OGG",
    "filepath": "/recordings/${ROOM_NAME}.ogg"
  }
}
EOF
)

echo "3. Starting egress recording..."
echo "$REQUEST_JSON" > /tmp/egress_request.json

EGRESS_RESPONSE=$(lk egress start --type room-composite /tmp/egress_request.json 2>&1) || true
echo "$EGRESS_RESPONSE"

EGRESS_ID=$(echo "$EGRESS_RESPONSE" | grep -o '"egress_id":\s*"[^"]*"' | cut -d'"' -f4)

if [ -z "$EGRESS_ID" ]; then
  # Try alternative parsing
  EGRESS_ID=$(echo "$EGRESS_RESPONSE" | grep -oE 'EG_[a-zA-Z0-9]+' | head -1)
fi

if [ -z "$EGRESS_ID" ]; then
  echo "ERROR: Failed to get egress ID"
  echo "Response: $EGRESS_RESPONSE"
  kill $PUBLISHER_PID 2>/dev/null || true
  lk room delete $ROOM_NAME 2>/dev/null || true
  exit 1
fi

echo "   Egress ID: $EGRESS_ID"

# 4. Wait for recording
echo "4. Recording for 5 seconds..."
sleep 5

# 5. Stop egress
echo "5. Stopping egress..."
lk egress stop --id $EGRESS_ID 2>&1 || true

# 6. Stop publisher
echo "6. Stopping publisher..."
kill $PUBLISHER_PID 2>/dev/null || true
wait $PUBLISHER_PID 2>/dev/null || true

# 7. Wait for file to be written
echo "7. Waiting for file..."
sleep 3

# 8. Check if file exists in container
echo "8. Checking recording file..."
if docker exec hmeet-egress-1 test -f "/recordings/${ROOM_NAME}.ogg"; then
  FILE_SIZE=$(docker exec hmeet-egress-1 stat -c%s "/recordings/${ROOM_NAME}.ogg" 2>/dev/null || echo "0")
  echo ""
  echo "=== SUCCESS ==="
  echo "Recording: /recordings/${ROOM_NAME}.ogg (${FILE_SIZE} bytes)"

  # Copy to local
  docker cp "hmeet-egress-1:/recordings/${ROOM_NAME}.ogg" "storage/recordings/" 2>/dev/null || true
  ls -la "storage/recordings/${ROOM_NAME}.ogg" 2>/dev/null || true
else
  echo ""
  echo "=== File not found ==="
  echo "Checking egress logs..."
  docker logs hmeet-egress-1 2>&1 | tail -20
fi

# Cleanup
lk room delete $ROOM_NAME 2>/dev/null || true
rm -f /tmp/egress_request.json
