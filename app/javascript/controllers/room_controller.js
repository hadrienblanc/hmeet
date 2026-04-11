import { Controller } from "@hotwired/stimulus"
import consumer from "channels/consumer"

export default class extends Controller {
  static values = {
    token: String,
    url: String,
    id: Number,
    isHost: Boolean,
    recording: Boolean,
    startUrl: String,
    stopUrl: String,
    endUrl: String,
    code: String,
    participantId: Number
  }

  static targets = ["grid", "micBtn", "cameraBtn", "screenBtn", "recordBtn", "recordingDoneBadge", "audioLevel", "sidebar", "participantList", "participantCount", "participantsBtn", "captions", "captionBox", "captionSpeaker", "captionText", "chatBtn", "chatPanel", "participantsPanel", "chatTab", "participantsTab", "chatMessages", "chatInput", "unreadBadge"]

  async connect() {
    try {
      await this.waitForLiveKit()

      const { Room, RoomEvent, VideoPresets } = window.LivekitClient

      this.room = new Room({
        adaptiveStream: true,
        dynacast: true,
        videoCaptureDefaults: {
          resolution: VideoPresets.h720.resolution
        }
      })

      this.participants = new Map()
      this.screenShareActive = false

      this.setupEventListeners()

      await this.room.connect(this.urlValue, this.tokenValue)

      try {
        await this.room.localParticipant.enableCameraAndMicrophone()
      } catch (mediaError) {
        console.warn("Could not access camera/microphone:", mediaError)
      }

      this.addLocalParticipant()
      this.updateGrid()
      this.updateControlButtons()
      this.startAudioLevelMonitoring()

      this.participantListTimeout = setTimeout(() => this.updateParticipantList(), 500)

      this.setupTranscriptionChannel()
      this.setupSpeechRecognition()

      this.setupChatChannel()
      this.unreadCount = 0
      this.chatPanelVisible = false

      this.boundBeforeUnload = this.handleBeforeUnload.bind(this)
      window.addEventListener("beforeunload", this.boundBeforeUnload)
    } catch (error) {
      console.error("Failed to connect to room:", error)
      document.body.innerHTML = `
        <div class="h-screen bg-gray-900 flex items-center justify-center">
          <div class="text-center text-white">
            <p class="text-xl mb-4">Impossible de rejoindre la salle</p>
            <p class="text-gray-400 mb-6">${this.escapeHtml(error.message || "Erreur de connexion")}</p>
            <a href="/" class="bg-blue-600 hover:bg-blue-500 px-6 py-2 rounded">Retour</a>
          </div>
        </div>
      `
    }
  }

  sendEndRoomBeacon() {
    if (!this.isHostValue || this.endRoomSent) return
    this.endRoomSent = true

    const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content
    if (csrfToken) {
      navigator.sendBeacon(this.endUrlValue, new URLSearchParams({ authenticity_token: csrfToken }))
    }
  }

  handleBeforeUnload(event) {
    this.sendEndRoomBeacon()
  }

  waitForLiveKit() {
    return new Promise((resolve, reject) => {
      if (window.LivekitClient) {
        resolve()
        return
      }

      const timeout = setTimeout(() => {
        reject(new Error("LiveKit n'a pas pu se charger"))
      }, 15000)

      window.addEventListener("livekit:loaded", () => {
        clearTimeout(timeout)
        resolve()
      }, { once: true })
    })
  }

  setupEventListeners() {
    const { RoomEvent } = window.LivekitClient

    this.room.on(RoomEvent.TrackSubscribed, (track, publication, participant) => {
      this.handleTrackSubscribed(track, publication, participant)
    })

    this.room.on(RoomEvent.TrackUnsubscribed, (track, publication, participant) => {
      this.handleTrackUnsubscribed(track, publication, participant)
    })

    this.room.on(RoomEvent.ParticipantConnected, (participant) => {
      this.addRemoteParticipant(participant)
      this.updateGrid()
      this.updateParticipantList()
    })

    this.room.on(RoomEvent.ParticipantDisconnected, (participant) => {
      this.removeParticipant(participant.identity)
      this.updateGrid()
      this.updateParticipantList()
    })

    this.room.on(RoomEvent.TrackMuted, (publication, participant) => {
      this.updateParticipantState(participant)
      this.updateParticipantList()
    })

    this.room.on(RoomEvent.TrackUnmuted, (publication, participant) => {
      this.updateParticipantState(participant)
      this.updateParticipantList()
    })

    this.room.on(RoomEvent.LocalTrackPublished, (publication) => {
      if (publication.source === "screen_share") {
        this.showScreenShare(publication.track, "Vous")
      }
      this.updateLocalVideo()
      this.updateControlButtons()
    })

    this.room.on(RoomEvent.LocalTrackUnpublished, (publication) => {
      if (publication.source === "screen_share") {
        this.hideScreenShare()
      }
      this.updateLocalVideo()
      this.updateControlButtons()
    })

    this.room.on(RoomEvent.ActiveSpeakersChanged, (speakers) => {
      this.updateActiveSpeakers(speakers)
    })

    this.room.on(RoomEvent.Reconnecting, () => {
      this.showConnectionStatus("Reconnexion en cours...")
    })

    this.room.on(RoomEvent.Reconnected, () => {
      this.hideConnectionStatus()
    })

    this.room.on(RoomEvent.Disconnected, () => {
      if (!this.intentionalDisconnect) {
        this.showConnectionStatus("Déconnecté — rechargez la page")
      }
    })

    this.room.on(RoomEvent.RecordingStatusChanged, (isRecording) => {
      this.recordingValue = isRecording
      this.showRecordingSpinner(false)
      this.updateRecordButton()

      if (isRecording) {
        this.startSpeechRecognition()
      } else {
        this.stopSpeechRecognition()
        this.showRecordingDoneBadge()
      }
    })
  }

  startAudioLevelMonitoring() {
    const updateAudioLevel = () => {
      if (!this.hasAudioLevelTarget) {
        this.audioLevelAnimationId = requestAnimationFrame(updateAudioLevel)
        return
      }

      const bars = this.audioLevelTarget.querySelectorAll(".audio-bar")
      const micEnabled = this.room?.localParticipant?.isMicrophoneEnabled

      // Try to set up analyzer if not already done
      if (!this.audioAnalyzer && micEnabled) {
        this.setupAudioAnalyzer()
      }

      let level = 0
      if (this.audioAnalyzer && micEnabled) {
        const dataArray = new Uint8Array(this.audioAnalyzer.frequencyBinCount)
        this.audioAnalyzer.getByteFrequencyData(dataArray)

        // Calculate average level from lower frequencies (voice range)
        const voiceRange = dataArray.slice(0, 32)
        const sum = voiceRange.reduce((a, b) => a + b, 0)
        level = sum / voiceRange.length / 255
      }

      // Update bars based on level
      bars.forEach((bar, index) => {
        const threshold = index * 0.1
        if (level > threshold && micEnabled) {
          const height = Math.min(100, 20 + (level * 400))
          bar.style.height = `${height}%`
          bar.classList.remove("bg-gray-600")
          bar.classList.add("bg-gray-300")
        } else {
          bar.style.height = "20%"
          bar.classList.remove("bg-gray-300")
          bar.classList.add("bg-gray-600")
        }
      })

      this.audioLevelAnimationId = requestAnimationFrame(updateAudioLevel)
    }

    updateAudioLevel()
  }

  setupAudioAnalyzer() {
    try {
      const micPublication = this.room.localParticipant.getTrackPublication("microphone")
      if (!micPublication?.track?.mediaStreamTrack) return

      const stream = new MediaStream([micPublication.track.mediaStreamTrack])
      this.audioContext = new AudioContext()
      const source = this.audioContext.createMediaStreamSource(stream)
      this.audioAnalyzer = this.audioContext.createAnalyser()
      this.audioAnalyzer.fftSize = 256
      this.audioAnalyzer.smoothingTimeConstant = 0.5
      source.connect(this.audioAnalyzer)
    } catch (e) {
      console.warn("Could not setup audio analyzer:", e)
    }
  }

  stopAudioLevelMonitoring() {
    if (this.audioLevelAnimationId) {
      cancelAnimationFrame(this.audioLevelAnimationId)
    }
    if (this.audioContext) {
      this.audioContext.close()
      this.audioContext = null
      this.audioAnalyzer = null
    }
  }

  addLocalParticipant() {
    const local = this.room.localParticipant
    this.participants.set("local", {
      identity: "local",
      name: "Vous",
      isLocal: true,
      participant: local
    })
    this.updateLocalVideo()
  }

  addRemoteParticipant(participant) {
    if (!this.participants.has(participant.identity)) {
      this.participants.set(participant.identity, {
        identity: participant.identity,
        name: participant.name || participant.identity,
        isLocal: false,
        participant: participant
      })
    }
  }

  removeParticipant(identity) {
    this.participants.delete(identity)
    const el = document.getElementById(`participant-${identity}`)
    if (el) el.remove()
  }

  handleTrackSubscribed(track, publication, participant) {
    this.addRemoteParticipant(participant)

    if (track.source === "screen_share") {
      this.showScreenShare(track, participant.name || participant.identity)
      return
    }

    const container = document.getElementById(`participant-${participant.identity}`)
    if (!container) {
      this.updateGrid()
      return
    }

    if (track.kind === "video") {
      const videoContainer = container.querySelector(".video-container")
      if (videoContainer) {
        const element = track.attach()
        element.classList.add("w-full", "h-full", "object-cover")
        videoContainer.innerHTML = ""
        videoContainer.appendChild(element)
        container.querySelector(".avatar-placeholder")?.classList.add("hidden")
      }
    }
  }

  handleTrackUnsubscribed(track, publication, participant) {
    if (track.source === "screen_share") {
      this.hideScreenShare()
      return
    }

    if (track.kind === "video") {
      const container = document.getElementById(`participant-${participant.identity}`)
      if (container) {
        const videoContainer = container.querySelector(".video-container")
        if (videoContainer) videoContainer.innerHTML = ""
        container.querySelector(".avatar-placeholder")?.classList.remove("hidden")
      }
    }
  }

  showScreenShare(track, name) {
    this.screenShareActive = true
    this.screenShareTrack = track
    this.screenShareName = name

    // Add screen share tile to grid
    this.addScreenShareTile(track, name)
    this.updateGrid()
  }

  hideScreenShare() {
    this.screenShareActive = false
    this.screenShareTrack = null
    this.screenShareName = null

    // Remove screen share tile from grid
    const screenTile = document.getElementById("screen-share-tile")
    if (screenTile) screenTile.remove()

    this.updateGrid()
  }

  addScreenShareTile(track, name) {
    // Remove existing tile if any
    const existing = document.getElementById("screen-share-tile")
    if (existing) existing.remove()

    const container = document.createElement("div")
    container.id = "screen-share-tile"
    container.className = "relative bg-gray-800 rounded-lg overflow-hidden flex items-center justify-center col-span-2 row-span-2"

    const element = track.attach()
    element.classList.add("w-full", "h-full", "object-contain")

    container.innerHTML = `
      <div class="absolute bottom-2 left-2 text-white text-sm bg-black/50 px-2 py-1 rounded z-10">
        ${this.escapeHtml(name)} - Partage d'écran
      </div>
    `
    container.prepend(element)

    // Insert at the beginning of the grid
    this.gridTarget.prepend(container)
  }

  updateParticipantState(participant) {
    const container = document.getElementById(`participant-${participant.identity}`)
    if (!container) return

    const micIcon = container.querySelector(".mic-indicator")
    if (micIcon) {
      const audioPublication = participant.getTrackPublication("microphone")
      const isMuted = audioPublication?.isMuted === true
      micIcon.classList.toggle("hidden", !isMuted)
    }
  }

  updateActiveSpeakers(speakers) {
    // Remove speaking indicator from all participants
    this.participants.forEach((data) => {
      const container = document.getElementById(`participant-${data.identity}`)
      if (container) {
        container.classList.remove("ring-2", "ring-green-500")
      }
    })

    // Add speaking indicator to active speakers
    speakers.forEach((participant) => {
      const identity = participant === this.room.localParticipant ? "local" : participant.identity
      const container = document.getElementById(`participant-${identity}`)
      if (container) {
        container.classList.add("ring-2", "ring-green-500")
      }
    })
  }

  updateLocalVideo() {
    const container = document.getElementById("participant-local")
    if (!container) return

    const videoContainer = container.querySelector(".video-container")
    const placeholder = container.querySelector(".avatar-placeholder")

    const track = this.room.localParticipant.getTrackPublication("camera")?.track

    if (track) {
      const element = track.attach()
      element.classList.add("w-full", "h-full", "object-cover", "mirror")
      videoContainer.innerHTML = ""
      videoContainer.appendChild(element)
      placeholder?.classList.add("hidden")
    } else {
      videoContainer.innerHTML = ""
      placeholder?.classList.remove("hidden")
    }
  }

  updateGrid() {
    const count = this.participants.size
    const gridClass = this.getGridClass(count, this.screenShareActive)
    this.gridTarget.className = `grid gap-2 h-full ${gridClass}`

    this.participants.forEach((data, key) => {
      let container = document.getElementById(`participant-${data.identity}`)

      if (!container) {
        container = this.createParticipantElement(data)
        this.gridTarget.appendChild(container)

        if (data.isLocal) {
          this.updateLocalVideo()
        } else {
          this.attachRemoteVideoTracks(data.participant, container)
        }
      }
    })
  }

  getGridClass(count, hasScreenShare = false) {
    if (hasScreenShare) {
      // Screen share takes 2x2, so we need at least 2 columns
      if (count <= 1) return "grid-cols-2 grid-rows-2"
      if (count <= 2) return "grid-cols-3 grid-rows-2"
      if (count <= 4) return "grid-cols-3 grid-rows-3"
      return "grid-cols-4 grid-rows-3"
    }

    if (count === 1) return "grid-cols-1"
    if (count === 2) return "grid-cols-2"
    if (count <= 4) return "grid-cols-2 grid-rows-2"
    if (count <= 6) return "grid-cols-3 grid-rows-2"
    if (count <= 9) return "grid-cols-3 grid-rows-3"
    return "grid-cols-4 grid-rows-3"
  }

  createParticipantElement(data) {
    const container = document.createElement("div")
    container.id = `participant-${data.identity}`

    if (this.screenShareActive) {
      container.className = "relative bg-gray-800 rounded-lg overflow-hidden flex items-center justify-center aspect-video flex-shrink-0"
    } else {
      container.className = "relative bg-gray-800 rounded-lg overflow-hidden flex items-center justify-center"
    }

    const safeName = this.escapeHtml(data.name)
    container.innerHTML = `
      <div class="video-container absolute inset-0"></div>
      <div class="avatar-placeholder flex items-center justify-center">
        <span class="text-white text-lg">${safeName}</span>
      </div>
      <div class="absolute bottom-2 left-2 flex items-center space-x-2">
        <span class="text-white text-sm bg-black/50 px-2 py-1 rounded">${safeName}</span>
        <span class="mic-indicator hidden text-white bg-red-500/80 p-1 rounded">
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5.586 15H4a1 1 0 01-1-1v-4a1 1 0 011-1h1.586l4.707-4.707C10.923 3.663 12 4.109 12 5v14c0 .891-1.077 1.337-1.707.707L5.586 15z"/>
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2"/>
          </svg>
        </span>
      </div>
    `

    return container
  }

  attachRemoteVideoTracks(participant, container) {
    participant.videoTrackPublications.forEach((publication) => {
      if (publication.track && publication.source !== "screen_share") {
        const videoContainer = container.querySelector(".video-container")
        const element = publication.track.attach()
        element.classList.add("w-full", "h-full", "object-cover")
        videoContainer.innerHTML = ""
        videoContainer.appendChild(element)
        container.querySelector(".avatar-placeholder")?.classList.add("hidden")
      }
    })
  }

  updateControlButtons() {
    const micEnabled = this.room.localParticipant.isMicrophoneEnabled
    const cameraEnabled = this.room.localParticipant.isCameraEnabled
    const screenEnabled = this.room.localParticipant.isScreenShareEnabled

    if (this.hasMicBtnTarget) {
      this.micBtnTarget.querySelector(".icon-on")?.classList.toggle("hidden", !micEnabled)
      this.micBtnTarget.querySelector(".icon-off")?.classList.toggle("hidden", micEnabled)
    }

    if (this.hasCameraBtnTarget) {
      this.cameraBtnTarget.querySelector(".icon-on")?.classList.toggle("hidden", !cameraEnabled)
      this.cameraBtnTarget.querySelector(".icon-off")?.classList.toggle("hidden", cameraEnabled)
    }

    if (this.hasScreenBtnTarget) {
      this.screenBtnTarget.classList.toggle("bg-green-600", screenEnabled)
      this.screenBtnTarget.classList.toggle("bg-gray-800", !screenEnabled)
    }
  }

  async toggleMic() {
    const enabled = this.room.localParticipant.isMicrophoneEnabled
    await this.room.localParticipant.setMicrophoneEnabled(!enabled)
    this.updateControlButtons()
    this.updateParticipantList()

    // Reset audio analyzer to reconnect with new mic state
    if (this.audioContext) {
      this.audioContext.close()
      this.audioContext = null
      this.audioAnalyzer = null
    }
  }

  async toggleCamera() {
    const enabled = this.room.localParticipant.isCameraEnabled
    await this.room.localParticipant.setCameraEnabled(!enabled)
    this.updateControlButtons()
    this.updateLocalVideo()
    this.updateParticipantList()
  }

  async shareScreen() {
    try {
      const enabled = this.room.localParticipant.isScreenShareEnabled
      await this.room.localParticipant.setScreenShareEnabled(!enabled)
      this.updateControlButtons()
    } catch (e) {
      console.warn("Screen share failed:", e)
    }
  }

  async toggleRecording() {
    if (!this.hasRecordBtnTarget) return

    const wasRecording = this.recordingValue
    const url = wasRecording ? this.stopUrlValue : this.startUrlValue

    // Hide badge when starting a new recording
    if (!wasRecording) {
      this.hideRecordingDoneBadge()
    }

    // Show spinner while waiting for LiveKit
    this.showRecordingSpinner(true)

    try {
      const response = await fetch(url, {
        method: "POST",
        headers: {
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content
        }
      })

      if (response.ok) {
        // For stop: update immediately (RecordingStatusChanged has ~20s delay)
        // For start: wait for RecordingStatusChanged event
        if (wasRecording) {
          this.recordingValue = false
          this.showRecordingSpinner(false)
          this.updateRecordButton()
          this.stopSpeechRecognition()
          this.showRecordingDoneBadge()
        }
      } else {
        this.showRecordingSpinner(false)
      }
    } catch (e) {
      console.error("Recording toggle failed:", e)
      this.showRecordingSpinner(false)
    }
  }

  showRecordingSpinner(show) {
    if (!this.hasRecordBtnTarget) return

    const icon = this.recordBtnTarget.querySelector(".record-icon")
    const spinner = this.recordBtnTarget.querySelector(".record-spinner")

    if (icon) icon.classList.toggle("hidden", show)
    if (spinner) spinner.classList.toggle("hidden", !show)
  }

  updateRecordButton() {
    if (!this.hasRecordBtnTarget) return

    const isRecording = this.recordingValue
    const btn = this.recordBtnTarget
    const icon = btn.querySelector(".record-icon")

    btn.classList.toggle("bg-red-600", isRecording)
    btn.classList.toggle("hover:bg-red-500", isRecording)
    btn.classList.toggle("bg-gray-800", !isRecording)
    btn.classList.toggle("hover:bg-gray-700", !isRecording)

    if (icon) {
      icon.setAttribute("fill", isRecording ? "currentColor" : "none")
    }
  }

  showRecordingDoneBadge() {
    if (!this.hasRecordingDoneBadgeTarget) return
    this.recordingDoneBadgeTarget.classList.remove("hidden")
  }

  hideRecordingDoneBadge() {
    if (!this.hasRecordingDoneBadgeTarget) return
    this.recordingDoneBadgeTarget.classList.add("hidden")
  }

  updateParticipantList() {
    // Always update count even if sidebar is hidden
    if (this.hasParticipantCountTarget) {
      this.participantCountTarget.textContent = this.participants.size
    }

    if (!this.hasParticipantListTarget) return

    this.participantListTarget.innerHTML = ""

    // Add each participant to the list
    this.participants.forEach((data) => {
      const participant = data.participant
      let isMuted, isCameraOff

      if (data.isLocal) {
        isMuted = !this.room.localParticipant.isMicrophoneEnabled
        isCameraOff = !this.room.localParticipant.isCameraEnabled
      } else {
        // For remote participants, only show muted if we have the track AND it's muted
        const audioPublication = participant.getTrackPublication("microphone")
        const videoPublication = participant.getTrackPublication("camera")
        isMuted = audioPublication?.isMuted === true
        isCameraOff = videoPublication?.isMuted === true
      }

      const item = document.createElement("div")
      item.className = "flex items-center justify-between p-2 rounded hover:bg-gray-700"
      item.innerHTML = `
        <span class="text-white text-sm truncate flex-1">${this.escapeHtml(data.name)}</span>
        <div class="flex items-center space-x-1 ml-2">
          ${isMuted ? `
            <span class="text-gray-400" title="Micro coupé">
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5.586 15H4a1 1 0 01-1-1v-4a1 1 0 011-1h1.586l4.707-4.707C10.923 3.663 12 4.109 12 5v14c0 .891-1.077 1.337-1.707.707L5.586 15z"/>
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2"/>
              </svg>
            </span>
          ` : ""}
          ${isCameraOff ? `
            <span class="text-gray-400" title="Caméra coupée">
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 10l4.553-2.276A1 1 0 0121 8.618v6.764a1 1 0 01-1.447.894L15 14M5 18h8a2 2 0 002-2V8a2 2 0 00-2-2H5a2 2 0 00-2 2v8a2 2 0 002 2z"/>
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M3 3l18 18"/>
              </svg>
            </span>
          ` : ""}
        </div>
      `
      this.participantListTarget.appendChild(item)
    })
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

    this.recognition.onresult = (event) => {
      if (!this.recordingValue) return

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
      // Restart if still recording
      if (this.recordingValue && this.recognition) {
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

  startSpeechRecognition() {
    if (!this.recognition) return
    this.recordingStartTime = Date.now()
    try {
      this.recognition.start()
    } catch (e) {
      // Already started
    }
  }

  stopSpeechRecognition() {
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

    // Hide after 5 seconds
    clearTimeout(this.captionTimeout)
    this.captionTimeout = setTimeout(() => {
      this.captionBoxTarget.classList.add("hidden")
    }, 5000)
  }

  setupChatChannel() {
    this.chatChannel = consumer.subscriptions.create(
      { channel: "ChatChannel", room_code: this.codeValue },
      {
        received: (data) => {
          this.displayChatMessage(data)

          // Increment unread count if chat panel is not visible
          if (!this.chatPanelVisible) {
            this.unreadCount++
            this.updateUnreadBadge()
          }
        }
      }
    )
  }

  displayChatMessage(data) {
    if (!this.hasChatMessagesTarget) return

    const messageEl = document.createElement("div")
    messageEl.className = "text-sm"
    messageEl.innerHTML = `
      <div class="flex items-baseline space-x-2">
        <span class="text-gray-400 font-medium">${this.escapeHtml(data.sender)}</span>
        <span class="text-gray-500 text-xs">${data.timestamp}</span>
      </div>
      <p class="text-white mt-0.5">${this.escapeHtml(data.content)}</p>
    `
    this.chatMessagesTarget.appendChild(messageEl)
    this.chatMessagesTarget.scrollTop = this.chatMessagesTarget.scrollHeight
  }

  escapeHtml(text) {
    const div = document.createElement("div")
    div.textContent = text
    return div.innerHTML
  }

  handleChatKeydown(event) {
    if (event.key === "Enter" && !event.shiftKey) {
      event.preventDefault()
      this.sendChatMessage()
    }
  }

  sendChatMessage() {
    if (!this.hasChatInputTarget || !this.chatChannel) return

    const content = this.chatInputTarget.value.trim()
    if (!content) return

    this.chatChannel.perform("send_message", {
      participant_id: this.participantIdValue,
      content: content
    })

    this.chatInputTarget.value = ""
  }

  toggleChat() {
    if (this.hasSidebarTarget) {
      const isHidden = this.sidebarTarget.classList.contains("hidden")

      if (isHidden) {
        // Show sidebar with chat panel
        this.sidebarTarget.classList.remove("hidden")
        this.showChatPanel()
      } else if (this.chatPanelVisible) {
        // Hide sidebar if chat is already showing
        this.sidebarTarget.classList.add("hidden")
        this.chatPanelVisible = false
      } else {
        // Switch to chat panel
        this.showChatPanel()
      }

      this.updateSidebarButtons()
    }
  }

  toggleParticipants() {
    if (this.hasSidebarTarget) {
      const isHidden = this.sidebarTarget.classList.contains("hidden")

      if (isHidden) {
        // Show sidebar with participants panel
        this.sidebarTarget.classList.remove("hidden")
        this.showParticipantsPanel()
      } else if (!this.chatPanelVisible) {
        // Hide sidebar if participants is already showing
        this.sidebarTarget.classList.add("hidden")
      } else {
        // Switch to participants panel
        this.showParticipantsPanel()
      }

      this.updateParticipantList()
      this.updateSidebarButtons()
    }
  }

  showChatPanel() {
    if (this.hasChatPanelTarget && this.hasParticipantsPanelTarget) {
      this.chatPanelTarget.classList.remove("hidden")
      this.participantsPanelTarget.classList.add("hidden")
      this.chatPanelVisible = true

      // Update tab styles
      if (this.hasChatTabTarget && this.hasParticipantsTabTarget) {
        this.chatTabTarget.classList.add("bg-gray-700", "text-white")
        this.chatTabTarget.classList.remove("text-gray-400")
        this.participantsTabTarget.classList.remove("bg-gray-700", "text-white")
        this.participantsTabTarget.classList.add("text-gray-400")
      }

      // Clear unread count
      this.unreadCount = 0
      this.updateUnreadBadge()

      // Scroll to bottom
      if (this.hasChatMessagesTarget) {
        this.chatMessagesTarget.scrollTop = this.chatMessagesTarget.scrollHeight
      }
    }
  }

  showParticipantsPanel() {
    if (this.hasChatPanelTarget && this.hasParticipantsPanelTarget) {
      this.chatPanelTarget.classList.add("hidden")
      this.participantsPanelTarget.classList.remove("hidden")
      this.chatPanelVisible = false

      // Update tab styles
      if (this.hasChatTabTarget && this.hasParticipantsTabTarget) {
        this.participantsTabTarget.classList.add("bg-gray-700", "text-white")
        this.participantsTabTarget.classList.remove("text-gray-400")
        this.chatTabTarget.classList.remove("bg-gray-700", "text-white")
        this.chatTabTarget.classList.add("text-gray-400")
      }

      this.updateParticipantList()
    }
  }

  updateSidebarButtons() {
    const isVisible = !this.sidebarTarget.classList.contains("hidden")

    if (this.hasChatBtnTarget) {
      this.chatBtnTarget.classList.toggle("bg-gray-600", isVisible && this.chatPanelVisible)
      this.chatBtnTarget.classList.toggle("bg-gray-800", !isVisible || !this.chatPanelVisible)
    }

    if (this.hasParticipantsBtnTarget) {
      this.participantsBtnTarget.classList.toggle("bg-gray-600", isVisible && !this.chatPanelVisible)
      this.participantsBtnTarget.classList.toggle("bg-gray-800", !isVisible || this.chatPanelVisible)
    }
  }

  updateUnreadBadge() {
    if (!this.hasUnreadBadgeTarget) return

    if (this.unreadCount > 0) {
      this.unreadBadgeTarget.textContent = this.unreadCount > 99 ? "99+" : this.unreadCount
      this.unreadBadgeTarget.classList.remove("hidden")
    } else {
      this.unreadBadgeTarget.classList.add("hidden")
    }
  }

  showConnectionStatus(message) {
    let banner = document.getElementById("connection-status")
    if (!banner) {
      banner = document.createElement("div")
      banner.id = "connection-status"
      banner.className = "fixed top-0 left-0 right-0 bg-yellow-600 text-white text-center py-2 text-sm z-50"
      document.body.prepend(banner)
    }
    banner.textContent = message
  }

  hideConnectionStatus() {
    document.getElementById("connection-status")?.remove()
  }

  disconnect() {
    window.removeEventListener("beforeunload", this.boundBeforeUnload)

    this.intentionalDisconnect = true
    this.sendEndRoomBeacon()

    // Clear all timeouts
    clearTimeout(this.captionTimeout)
    clearTimeout(this.participantListTimeout)
    clearTimeout(this.recognitionRestartTimeout)

    this.stopAudioLevelMonitoring()
    this.stopSpeechRecognition()
    this.recognition = null

    this.transcriptionChannel?.unsubscribe()
    this.chatChannel?.unsubscribe()
    this.room?.disconnect()
  }

  async leave() {
    // End room if host (also stops recording)
    if (this.isHostValue) {
      try {
        await fetch(this.endUrlValue, {
          method: "POST",
          headers: {
            "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content
          }
        })
      } catch (e) {
        console.error("Failed to end room on leave:", e)
      }
    }

    this.room?.disconnect()
    window.location.href = "/"
  }
}
