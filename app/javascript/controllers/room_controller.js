import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    token: String,
    url: String
  }

  static targets = ["grid", "localVideo"]

  async connect() {
    const { Room, RoomEvent, VideoPresets } = window.LivekitClient

    this.room = new Room({
      adaptiveStream: true,
      dynacast: true,
      videoCaptureDefaults: {
        resolution: VideoPresets.h720.resolution
      }
    })

    this.setupEventListeners()

    await this.room.connect(this.urlValue, this.tokenValue)
    await this.room.localParticipant.enableCameraAndMicrophone()

    this.attachLocalVideo()
  }

  setupEventListeners() {
    const { RoomEvent } = window.LivekitClient

    this.room.on(RoomEvent.TrackSubscribed, (track, publication, participant) => {
      if (track.kind === "video") {
        this.attachRemoteVideo(track, participant)
      }
    })

    this.room.on(RoomEvent.TrackUnsubscribed, (track, publication, participant) => {
      this.removeParticipantVideo(participant.identity)
    })

    this.room.on(RoomEvent.ParticipantDisconnected, (participant) => {
      this.removeParticipantVideo(participant.identity)
    })
  }

  attachLocalVideo() {
    const track = this.room.localParticipant.getTrackPublication("camera")?.track
    if (track) {
      const element = track.attach()
      element.classList.add("w-full", "h-full", "object-cover", "rounded-lg")
      this.localVideoTarget.innerHTML = ""
      this.localVideoTarget.appendChild(element)
    }
  }

  attachRemoteVideo(track, participant) {
    let container = document.getElementById(`participant-${participant.identity}`)

    if (!container) {
      container = document.createElement("div")
      container.id = `participant-${participant.identity}`
      container.className = "relative aspect-video bg-gray-800 rounded-lg overflow-hidden"
      container.innerHTML = `
        <div class="absolute bottom-2 left-2 text-white text-sm bg-black/50 px-2 py-1 rounded">
          ${participant.name || participant.identity}
        </div>
      `
      this.gridTarget.appendChild(container)
    }

    const element = track.attach()
    element.classList.add("w-full", "h-full", "object-cover")
    container.prepend(element)
  }

  removeParticipantVideo(identity) {
    const container = document.getElementById(`participant-${identity}`)
    if (container) container.remove()
  }

  toggleMic() {
    const enabled = this.room.localParticipant.isMicrophoneEnabled
    this.room.localParticipant.setMicrophoneEnabled(!enabled)
  }

  toggleCamera() {
    const enabled = this.room.localParticipant.isCameraEnabled
    this.room.localParticipant.setCameraEnabled(!enabled)
  }

  async shareScreen() {
    const enabled = this.room.localParticipant.isScreenShareEnabled
    await this.room.localParticipant.setScreenShareEnabled(!enabled)
  }

  disconnect() {
    this.room?.disconnect()
  }

  leave() {
    this.room?.disconnect()
    window.location.href = "/"
  }
}
