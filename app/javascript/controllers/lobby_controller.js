import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["video", "placeholder", "micBtn", "cameraBtn", "audioLevel"]

  connect() {
    this.micEnabled = true
    this.cameraEnabled = true
    this.stream = null
    this.audioContext = null
    this.audioAnalyzer = null
    this.animationId = null

    navigator.mediaDevices.getUserMedia({ video: true, audio: true })
      .then(stream => {
        this.stream = stream
        this.videoTarget.srcObject = stream
        this.videoTarget.classList.remove("hidden")
        this.placeholderTarget.classList.add("hidden")
        this.setupAudioAnalyzer()
      })
      .catch(() => {
        this.placeholderTarget.textContent = "Caméra non disponible"
      })
  }

  setupAudioAnalyzer() {
    this.audioContext = new AudioContext()
    const source = this.audioContext.createMediaStreamSource(this.stream)
    this.audioAnalyzer = this.audioContext.createAnalyser()
    this.audioAnalyzer.fftSize = 256
    this.audioAnalyzer.smoothingTimeConstant = 0.5
    source.connect(this.audioAnalyzer)
    this.updateAudioLevel()
  }

  updateAudioLevel() {
    if (!this.audioAnalyzer) return

    const bars = this.audioLevelTarget.querySelectorAll(".audio-bar")
    const dataArray = new Uint8Array(this.audioAnalyzer.frequencyBinCount)
    this.audioAnalyzer.getByteFrequencyData(dataArray)

    const voiceRange = dataArray.slice(0, 32)
    const sum = voiceRange.reduce((a, b) => a + b, 0)
    const level = sum / voiceRange.length / 255

    bars.forEach((bar, index) => {
      const threshold = index * 0.08
      if (level > threshold && this.micEnabled) {
        const height = Math.min(100, 20 + (level * 400))
        bar.style.height = `${height}%`
        bar.classList.remove("bg-gray-300")
        bar.classList.add("bg-gray-700")
      } else {
        bar.style.height = "20%"
        bar.classList.remove("bg-gray-700")
        bar.classList.add("bg-gray-300")
      }
    })

    this.animationId = requestAnimationFrame(() => this.updateAudioLevel())
  }

  toggleMic() {
    if (!this.stream) return
    this.micEnabled = !this.micEnabled
    this.stream.getAudioTracks().forEach(track => track.enabled = this.micEnabled)
    this.micBtnTarget.querySelector(".icon-on").classList.toggle("hidden", !this.micEnabled)
    this.micBtnTarget.querySelector(".icon-off").classList.toggle("hidden", this.micEnabled)
  }

  toggleCamera() {
    if (!this.stream) return
    this.cameraEnabled = !this.cameraEnabled
    this.stream.getVideoTracks().forEach(track => track.enabled = this.cameraEnabled)
    this.cameraBtnTarget.querySelector(".icon-on").classList.toggle("hidden", !this.cameraEnabled)
    this.cameraBtnTarget.querySelector(".icon-off").classList.toggle("hidden", this.cameraEnabled)
    this.videoTarget.classList.toggle("hidden", !this.cameraEnabled)
    this.placeholderTarget.classList.toggle("hidden", this.cameraEnabled)
    if (!this.cameraEnabled) {
      this.placeholderTarget.textContent = "Caméra désactivée"
    }
  }

  disconnect() {
    if (this.animationId) {
      cancelAnimationFrame(this.animationId)
    }
    if (this.audioContext) {
      this.audioContext.close()
    }
    if (this.stream) {
      this.stream.getTracks().forEach(track => track.stop())
    }
  }
}
