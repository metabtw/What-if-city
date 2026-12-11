window.whatIfCapture = {
  recorder: null,
  clip: null,
  frame: 0,
  state: "idle",

  supported() {
    return typeof MediaRecorder !== "undefined" &&
      typeof HTMLCanvasElement.prototype.captureStream === "function" &&
      Boolean(this.format());
  },

  format() {
    return ["video/mp4;codecs=avc1.42001E", "video/mp4;codecs=avc1", "video/webm;codecs=vp9", "video/webm;codecs=vp8"].find(
      format => MediaRecorder.isTypeSupported(format)
    );
  },

  start() {
    if (!this.supported() || this.recorder) return false;

    const output = document.createElement("canvas");
    const source = document.querySelector("#canvas");
    output.width = 720;
    output.height = 1280;
    const ctx = output.getContext("2d", { alpha: false });
    const chunks = [];

    try {
      const format = this.format();
      const stream = output.captureStream(30);
      const recorder = new MediaRecorder(stream, { mimeType: format, videoBitsPerSecond: 3500000 });
      recorder.ondataavailable = event => {
        if (event.data.size) chunks.push(event.data);
      };
      recorder.onerror = () => { this.state = "error"; };
      recorder.onstop = () => {
        stream.getTracks().forEach(track => track.stop());
        this.recorder = null;
        this.clip = this.state === "error" || chunks.length === 0 ? null : new Blob(chunks, { type: format });
        this.state = this.clip ? "ready" : "error";
      };
      const copy = () => {
        const zoom = Math.min(source.width / 450, source.height / 880);
        const x = (source.width - 450 * zoom) / 2;
        const y = (source.height - 880 * zoom) / 2 + 40 * zoom;
        ctx.drawImage(source, x, y, 450 * zoom, 800 * zoom, 0, 0, 720, 1280);
        this.frame = requestAnimationFrame(copy);
      };
      this.clip = null;
      this.recorder = recorder;
      this.state = "recording";
      copy();
      recorder.start(250);
      return true;
    } catch {
      this.state = "error";
      this.recorder = null;
      cancelAnimationFrame(this.frame);
      return false;
    }
  },

  stop() {
    cancelAnimationFrame(this.frame);
    if (this.recorder?.state === "recording") this.recorder.stop();
  },

  save() {
    if (!this.clip) return;
    const extension = this.clip.type.startsWith("video/mp4") ? "mp4" : "webm";
    const file = new File([this.clip], `whatif-city.${extension}`, { type: this.clip.type });
    if (navigator.canShare?.({ files: [file] })) {
      navigator.share({ files: [file], title: "WhatIf City" }).catch(error => {
        if (error.name !== "AbortError") this.download(file);
      });
    } else {
      this.download(file);
    }
  },

  download(file) {
    const link = document.createElement("a");
    link.href = URL.createObjectURL(file);
    link.download = file.name;
    link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 1000);
  }
};
