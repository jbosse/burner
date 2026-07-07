// Proximity voice: a WebRTC mesh with everyone in your room who has voice on.
// The LiveView socket is the signaling channel; media flows peer-to-peer.
//
// Protocol: the server pushes "voice:peers" (authoritative peer list) and
// relays "voice:signal" blobs between clients. For each new pair, the lower
// character id makes the offer, so both sides agree without negotiation.

const ICE_SERVERS = [{urls: "stun:stun.l.google.com:19302"}]

export const VoiceChat = {
  mounted() {
    this.myId = parseInt(this.el.dataset.myId)
    this.peers = new Map() // peerId -> RTCPeerConnection
    this.stream = null
    this.muted = true // join muted; hot mics are rude

    this.muteBtn = document.getElementById("voice-mute")
    this.status = document.getElementById("voice-status")
    this.audioContainer = document.getElementById("voice-audio")

    this.muteBtn.addEventListener("click", () => this.toggleMute())

    this.handleEvent("voice:peers", ({peers}) => this.syncPeers(peers))
    this.handleEvent("voice:signal", ({from, data}) => this.onSignal(from, data))
    this.handleEvent("voice:off", () => this.teardown())
  },

  destroyed() {
    this.teardown()
  },

  async ensureMic() {
    if (this.stream) return true
    try {
      this.stream = await navigator.mediaDevices.getUserMedia({audio: true})
      this.setMuted(true)
      this.muteBtn.classList.remove("hidden")
      return true
    } catch (error) {
      this.status.textContent = "mic blocked — check browser permissions"
      return false
    }
  },

  async syncPeers(peerList) {
    if (!(await this.ensureMic())) return

    const wanted = new Map(peerList.map((p) => [p.id, p]))

    // Drop connections to peers who left the room or muted out
    for (const [id, pc] of this.peers) {
      if (!wanted.has(id)) this.dropPeer(id)
    }

    // Connect to new peers; lower id initiates the offer
    for (const [id] of wanted) {
      if (!this.peers.has(id) && this.myId < id) {
        this.connectTo(id, true)
      }
    }

    this.updateStatus(wanted.size)
  },

  connectTo(peerId, initiator) {
    const pc = new RTCPeerConnection({iceServers: ICE_SERVERS})
    this.peers.set(peerId, pc)

    for (const track of this.stream.getTracks()) pc.addTrack(track, this.stream)

    pc.onicecandidate = ({candidate}) => {
      if (candidate) this.signal(peerId, {candidate})
    }

    pc.ontrack = ({streams: [stream]}) => this.attachAudio(peerId, stream)

    pc.onconnectionstatechange = () => {
      if (["failed", "closed", "disconnected"].includes(pc.connectionState)) {
        this.dropPeer(peerId)
      }
    }

    if (initiator) {
      pc.onnegotiationneeded = async () => {
        await pc.setLocalDescription(await pc.createOffer())
        this.signal(peerId, {sdp: pc.localDescription})
      }
    }

    return pc
  },

  async onSignal(from, data) {
    if (!(await this.ensureMic())) return
    let pc = this.peers.get(from) || this.connectTo(from, false)

    try {
      if (data.sdp) {
        await pc.setRemoteDescription(data.sdp)
        if (data.sdp.type === "offer") {
          await pc.setLocalDescription(await pc.createAnswer())
          this.signal(from, {sdp: pc.localDescription})
        }
      } else if (data.candidate) {
        await pc.addIceCandidate(data.candidate)
      }
    } catch (error) {
      console.error("voice signal failed", error)
    }
  },

  signal(to, data) {
    this.pushEvent("voice_signal", {to, data})
  },

  attachAudio(peerId, stream) {
    let audio = document.getElementById(`voice-audio-${peerId}`)
    if (!audio) {
      audio = document.createElement("audio")
      audio.id = `voice-audio-${peerId}`
      audio.autoplay = true
      this.audioContainer.appendChild(audio)
    }
    audio.srcObject = stream
  },

  dropPeer(peerId) {
    const pc = this.peers.get(peerId)
    if (pc) pc.close()
    this.peers.delete(peerId)
    document.getElementById(`voice-audio-${peerId}`)?.remove()
    this.updateStatus(this.peers.size)
  },

  toggleMute() {
    this.setMuted(!this.muted)
  },

  setMuted(muted) {
    this.muted = muted
    if (this.stream) {
      for (const track of this.stream.getAudioTracks()) track.enabled = !muted
    }
    this.muteBtn.textContent = muted ? "Unmute" : "Mute"
    this.muteBtn.classList.toggle("btn-warning", muted)
    this.muteBtn.classList.toggle("btn-success", !muted)
  },

  updateStatus(count) {
    this.status.textContent =
      count === 0 ? "voice on — nobody else here" : `connected: ${count}`
  },

  teardown() {
    for (const [id] of this.peers) this.dropPeer(id)
    if (this.stream) {
      for (const track of this.stream.getTracks()) track.stop()
      this.stream = null
    }
    this.muted = true
    this.muteBtn.classList.add("hidden")
    this.status.textContent = ""
  },
}
