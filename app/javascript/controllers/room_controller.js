import { Controller } from "@hotwired/stimulus"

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

  static targets = ["grid", "micBtn", "cameraBtn", "screenBtn", "recordBtn",
                     "recordingDoneBadge", "audioLevel", "participantList", "participantCount"]

  async connect() {
    try {
      await this.waitForLiveKit()

      const { Room, RoomEvent, VideoPresets } = window.LivekitClient

      this.room = new Room({
        adaptiveStream: true,
        dynacast: true,
        videoCaptureDefaults: {
          // 360p default — cuts per-stream bandwidth ~60% vs 720p, which
          // matters on larger rooms (N² streams on the SFU).
          resolution: VideoPresets.h360.resolution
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

  // Tab close / refresh / in-app navigation used to end the room via a
  // beacon. This killed the meeting for every participant when the host
  // accidentally refreshed the page. The room now only ends via the
  // explicit Leave button, which makes a fetch to end_url in leave().
  handleBeforeUnload(event) {
    // intentionally no-op; kept so the listener can still be added/removed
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

  // --- LiveKit events ---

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

      // Dispatch event for transcription controller
      this.element.dispatchEvent(new CustomEvent("recording-changed", {
        detail: { recording: isRecording },
        bubbles: true
      }))
    })
  }

  // --- Audio level ---

  startAudioLevelMonitoring() {
    const updateAudioLevel = () => {
      // Pause when tab is hidden or target missing
      if (document.hidden || !this.hasAudioLevelTarget) {
        this.audioLevelAnimationId = requestAnimationFrame(updateAudioLevel)
        return
      }

      const bars = this.audioLevelTarget.querySelectorAll(".audio-bar")
      const micEnabled = this.room?.localParticipant?.isMicrophoneEnabled

      if (!this.audioAnalyzer && micEnabled) {
        this.setupAudioAnalyzer()
      }

      let level = 0
      if (this.audioAnalyzer && micEnabled) {
        const dataArray = new Uint8Array(this.audioAnalyzer.frequencyBinCount)
        this.audioAnalyzer.getByteFrequencyData(dataArray)
        const voiceRange = dataArray.slice(0, 32)
        const sum = voiceRange.reduce((a, b) => a + b, 0)
        level = sum / voiceRange.length / 255
      }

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

  // --- Participants & grid ---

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
    this.addScreenShareTile(track, name)
    this.updateGrid()
  }

  hideScreenShare() {
    this.screenShareActive = false
    const screenTile = document.getElementById("screen-share-tile")
    if (screenTile) screenTile.remove()
    this.updateGrid()
  }

  addScreenShareTile(track, name) {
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
    this.participants.forEach((data) => {
      const container = document.getElementById(`participant-${data.identity}`)
      if (container) {
        container.classList.remove("ring-2", "ring-green-500")
      }
    })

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

    this.participants.forEach((data) => {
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

  updateParticipantList() {
    // Debounce rapid successive calls (e.g. burst of join/leave events)
    clearTimeout(this.participantListDebounce)
    this.participantListDebounce = setTimeout(() => this._updateParticipantListNow(), 50)
  }

  _updateParticipantListNow() {
    if (this.hasParticipantCountTarget) {
      this.participantCountTarget.textContent = this.participants.size
    }

    if (!this.hasParticipantListTarget) return
    this.participantListTarget.innerHTML = ""

    this.participants.forEach((data) => {
      const participant = data.participant
      let isMuted, isCameraOff

      if (data.isLocal) {
        isMuted = !this.room.localParticipant.isMicrophoneEnabled
        isCameraOff = !this.room.localParticipant.isCameraEnabled
      } else {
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

  // --- Controls ---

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

  // --- Recording ---

  async toggleRecording() {
    if (!this.hasRecordBtnTarget) return
    // Guard against rapid double-clicks: without this, a fast second click
    // could read a stale recordingValue (already flipped by the first
    // response) and fire the opposite action — e.g. accidentally restart
    // recording immediately after stopping.
    if (this.recordingInFlight) return
    this.recordingInFlight = true

    const wasRecording = this.recordingValue
    const url = wasRecording ? this.stopUrlValue : this.startUrlValue

    if (!wasRecording) {
      this.hideRecordingDoneBadge()
    }

    this.showRecordingSpinner(true)

    try {
      const response = await fetch(url, {
        method: "POST",
        headers: {
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content
        }
      })

      if (response.ok) {
        if (wasRecording) {
          this.recordingValue = false
          this.showRecordingSpinner(false)
          this.updateRecordButton()
          this.element.dispatchEvent(new CustomEvent("recording-changed", {
            detail: { recording: false },
            bubbles: true
          }))
          this.showRecordingDoneBadge()
        }
      } else {
        this.showRecordingSpinner(false)
      }
    } catch (e) {
      console.error("Recording toggle failed:", e)
      this.showRecordingSpinner(false)
    } finally {
      this.recordingInFlight = false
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

  // --- Connection status ---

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

  // --- Utilities ---

  escapeHtml(text) {
    const div = document.createElement("div")
    div.textContent = text
    return div.innerHTML
  }

  // --- Lifecycle ---

  disconnect() {
    window.removeEventListener("beforeunload", this.boundBeforeUnload)
    this.intentionalDisconnect = true
    // Do NOT end the room here: Stimulus#disconnect fires on any controller
    // teardown (Turbo navigation, page unload, DOM removal) and would kill
    // the meeting for every participant. End only via the Leave button.
    clearTimeout(this.participantListTimeout)
    clearTimeout(this.participantListDebounce)
    this.stopAudioLevelMonitoring()
    this.room?.disconnect()
  }

  async leave() {
    if (this.isHostValue) {
      try {
        await fetch(this.endUrlValue, {
          method: "POST",
          headers: {
            "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content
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
