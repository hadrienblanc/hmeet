import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    token: String,
    url: String
  }

  static targets = ["grid", "micBtn", "cameraBtn", "screenBtn", "screenArea", "screenContainer", "resizer", "participantsArea"]

  async connect() {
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
    this.sidebarWidth = 300

    this.setupEventListeners()

    await this.room.connect(this.urlValue, this.tokenValue)
    await this.room.localParticipant.enableCameraAndMicrophone()

    this.addLocalParticipant()
    this.updateGrid()
    this.updateControlButtons()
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
    })

    this.room.on(RoomEvent.ParticipantDisconnected, (participant) => {
      this.removeParticipant(participant.identity)
      this.updateGrid()
    })

    this.room.on(RoomEvent.TrackMuted, (publication, participant) => {
      this.updateParticipantState(participant)
    })

    this.room.on(RoomEvent.TrackUnmuted, (publication, participant) => {
      this.updateParticipantState(participant)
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

    // Resize listeners
    this.boundDoResize = this.doResize.bind(this)
    this.boundStopResize = this.stopResize.bind(this)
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

    // Show screen area and resizer
    this.screenAreaTarget.classList.remove("hidden")
    this.resizerTarget.classList.remove("hidden")

    // Set sidebar width
    this.participantsAreaTarget.style.width = `${this.sidebarWidth}px`
    this.participantsAreaTarget.style.flex = "none"

    // Attach video
    const element = track.attach()
    element.classList.add("w-full", "h-full", "object-contain")
    this.screenContainerTarget.innerHTML = `
      <div class="absolute bottom-2 left-2 text-white text-sm bg-black/50 px-2 py-1 rounded">
        ${name} - Partage d'écran
      </div>
    `
    this.screenContainerTarget.prepend(element)

    // Update grid for sidebar mode
    this.updateGridForSidebar()
  }

  hideScreenShare() {
    this.screenShareActive = false

    // Hide screen area and resizer
    this.screenAreaTarget.classList.add("hidden")
    this.resizerTarget.classList.add("hidden")
    this.screenContainerTarget.innerHTML = ""

    // Reset participants area
    this.participantsAreaTarget.style.width = ""
    this.participantsAreaTarget.style.flex = "1"

    // Update grid for normal mode
    this.updateGrid()
  }

  updateGridForSidebar() {
    this.gridTarget.className = "flex flex-col gap-2 h-full overflow-y-auto"
  }

  startResize(event) {
    event.preventDefault()
    this.isResizing = true
    document.addEventListener("mousemove", this.boundDoResize)
    document.addEventListener("mouseup", this.boundStopResize)
  }

  doResize(event) {
    if (!this.isResizing) return

    const containerRect = this.participantsAreaTarget.parentElement.getBoundingClientRect()
    const newWidth = containerRect.right - event.clientX

    if (newWidth >= 200 && newWidth <= 600) {
      this.sidebarWidth = newWidth
      this.participantsAreaTarget.style.width = `${newWidth}px`
    }
  }

  stopResize() {
    this.isResizing = false
    document.removeEventListener("mousemove", this.boundDoResize)
    document.removeEventListener("mouseup", this.boundStopResize)
  }

  updateParticipantState(participant) {
    const container = document.getElementById(`participant-${participant.identity}`)
    if (!container) return

    const micIcon = container.querySelector(".mic-indicator")
    if (micIcon) {
      const isMuted = !participant.isMicrophoneEnabled
      micIcon.classList.toggle("hidden", !isMuted)
    }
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
    if (this.screenShareActive) {
      this.updateGridForSidebar()
    } else {
      const count = this.participants.size
      const gridClass = this.getGridClass(count)
      this.gridTarget.className = `grid gap-2 h-full ${gridClass}`
    }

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

  getGridClass(count) {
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

    container.innerHTML = `
      <div class="video-container absolute inset-0"></div>
      <div class="avatar-placeholder flex items-center justify-center">
        <span class="text-white text-lg">${data.name}</span>
      </div>
      <div class="absolute bottom-2 left-2 flex items-center space-x-2">
        <span class="text-white text-sm bg-black/50 px-2 py-1 rounded">${data.name}</span>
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
  }

  async toggleCamera() {
    const enabled = this.room.localParticipant.isCameraEnabled
    await this.room.localParticipant.setCameraEnabled(!enabled)
    this.updateControlButtons()
    this.updateLocalVideo()
  }

  async shareScreen() {
    const enabled = this.room.localParticipant.isScreenShareEnabled
    await this.room.localParticipant.setScreenShareEnabled(!enabled)
    this.updateControlButtons()
  }

  disconnect() {
    this.room?.disconnect()
  }

  leave() {
    this.room?.disconnect()
    window.location.href = "/"
  }
}
