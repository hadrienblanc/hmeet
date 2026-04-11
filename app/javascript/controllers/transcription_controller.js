import { Controller } from "@hotwired/stimulus"
import consumer from "channels/consumer"

export default class extends Controller {
  static values = {
    code: String,
    participantId: Number
  }

  static targets = ["captionBox", "captionSpeaker", "captionText"]

  connect() {
    this.setupTranscriptionChannel()
    this.setupSpeechRecognition()
  }

  setupTranscriptionChannel() {
    this.transcriptionChannel = consumer.subscriptions.create(
      { channel: "TranscriptionChannel", room_code: this.codeValue },
      {
        received: (data) => {
          if (data.type === "segment") {
            this.showCaption(data.speaker, data.text)
          }
        }
      }
    )
  }

  setupSpeechRecognition() {
    const SpeechRecognition = window.SpeechRecognition || window.webkitSpeechRecognition
    if (!SpeechRecognition) {
      console.warn("Speech recognition not supported")
      return
    }

    this.recognition = new SpeechRecognition()
    this.recognition.continuous = true
    this.recognition.interimResults = true
    this.recognition.lang = "fr-FR"

    this.recordingStartTime = null
    this.isRecording = false

    this.recognition.onresult = (event) => {
      if (!this.isRecording) return

      const result = event.results[event.results.length - 1]
      const text = result[0].transcript.trim()

      if (text && this.transcriptionChannel) {
        const startedAt = this.recordingStartTime
          ? (Date.now() - this.recordingStartTime) / 1000
          : 0

        this.transcriptionChannel.perform("send_segment", {
          participant_id: this.participantIdValue,
          text: text,
          started_at: startedAt,
          is_final: result.isFinal
        })
      }
    }

    this.recognition.onerror = (event) => {
      if (event.error !== "no-speech") {
        console.warn("Speech recognition error:", event.error)
      }
    }

    this.recognition.onend = () => {
      if (this.isRecording && this.recognition) {
        this.recognitionRestartTimeout = setTimeout(() => {
          try {
            this.recognition.start()
          } catch (e) {
            // Already started
          }
        }, 100)
      }
    }
  }

  handleRecordingChanged(event) {
    if (event.detail.recording) {
      this.startRecording()
    } else {
      this.stopRecording()
    }
  }

  startRecording() {
    if (!this.recognition) return
    this.isRecording = true
    this.recordingStartTime = Date.now()
    try {
      this.recognition.start()
    } catch (e) {
      // Already started
    }
  }

  stopRecording() {
    this.isRecording = false
    if (!this.recognition) return
    try {
      this.recognition.stop()
    } catch (e) {
      // Already stopped
    }
  }

  showCaption(speaker, text) {
    if (!this.hasCaptionBoxTarget) return

    this.captionSpeakerTarget.textContent = speaker + ":"
    this.captionTextTarget.textContent = text
    this.captionBoxTarget.classList.remove("hidden")

    clearTimeout(this.captionTimeout)
    this.captionTimeout = setTimeout(() => {
      this.captionBoxTarget.classList.add("hidden")
    }, 5000)
  }

  disconnect() {
    clearTimeout(this.captionTimeout)
    clearTimeout(this.recognitionRestartTimeout)
    this.stopRecording()
    this.recognition = null
    this.transcriptionChannel?.unsubscribe()
  }
}
