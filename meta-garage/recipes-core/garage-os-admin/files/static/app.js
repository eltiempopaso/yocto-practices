const $ = id => document.getElementById(id);

let uploading = false;
let upgrading = false;

async function request(url, options = {}) {
    const response = await fetch(url, options);
    const data = await response.json();

    if (!response.ok) {
        throw new Error(data.error || "Request failed");
    }

    return data;
}

async function loadSystemStatus() {
    try {
        const data = await request("/api/status");

        $("current-version").textContent = data.version;
        $("active-slot").textContent = data.slot;
        $("machine").textContent = data.machine;
        $("connection").textContent = "Online";
        $("connection").className = "status online";

    } catch (error) {
        $("connection").textContent = "Offline";
        $("connection").className = "status offline";
    }
}

async function loadFirmwareStatus() {
    try {
        const data = await request("/api/firmware/status");

        $("firmware-info").classList.toggle(
            "hidden", !data.available
        );

        if (data.available) {
            $("available-version").textContent =
                data.available_version;
        }

        if (data.running) {
            upgrading = true;
            $("upgrade-status").textContent =
                "Firmware installation in progress...";
        } else if (data.result) {
            upgrading = false;
            $("upgrade-status").textContent = data.message;
            $("upgrade-button").disabled = false;
        }

    } catch (error) {
        console.error(error);
    }
}

$("upload-button").addEventListener("click", async () => {
    if (uploading || upgrading) return;

    const file = $("firmware-file").files[0];

    if (!file) {
        $("upload-message").textContent =
            "Please select a firmware package.";
        return;
    }

    uploading = true;
    $("upload-button").disabled = true;
    $("upload-message").textContent = "Uploading...";
    $("upload-progress").classList.remove("hidden");

    const xhr = new XMLHttpRequest();

    xhr.open("POST", "/api/firmware/upload");

    xhr.setRequestHeader("X-Filename", encodeURIComponent(file.name));
    xhr.setRequestHeader("Content-Type", "application/octet-stream");

    xhr.upload.onprogress = event => {
        if (event.lengthComputable) {
            const percent = Math.round(
                event.loaded / event.total * 100
            );

            $("progress-bar").style.width = percent + "%";
        }
    };

    xhr.onload = () => {
        uploading = false;
        $("upload-button").disabled = false;

        let data;

        try {
            data = JSON.parse(xhr.responseText);
        } catch {
            $("upload-message").textContent =
                "Invalid server response.";
            return;
        }

        if (xhr.status < 200 || xhr.status >= 300) {
            $("upload-message").textContent =
                data.error || "Upload failed.";
            return;
        }

        $("upload-message").textContent =
            "Firmware uploaded and validated.";

        loadFirmwareStatus();
    };

    xhr.onerror = () => {
        uploading = false;
        $("upload-button").disabled = false;
        $("upload-message").textContent = "Upload failed.";
    };

    xhr.send(file);
});

$("upgrade-button").addEventListener("click", async () => {
    if (upgrading || uploading) return;

    if (!confirm("Install this firmware?")) return;

    try {
        const data = await request(
            "/api/firmware/upgrade",
            { method: "POST" }
        );

        upgrading = true;
        $("upgrade-button").disabled = true;
        $("upgrade-status").textContent = data.message;

    } catch (error) {
        $("upgrade-status").textContent = error.message;
    }
});

async function refresh() {
    await loadSystemStatus();
    await loadFirmwareStatus();
}

refresh();
setInterval(refresh, 3000);