extends Node
## Release checks are passive; installing requires an explicit second click.
signal status_changed(message: String, download_url: String)
const BUILD = 16
const VERSION = "0.15.1"
const CHECK_SECONDS = 900.0
const RELEASE_ROOT = "https://github.com/GFH-GhostsFromHell/global-dominion/releases/"
var request_node: HTTPRequest
var installer_request: HTTPRequest
var check_timer: Timer
var busy = false
var download_url = ""
var checksum = ""
var installer_path = ""
var downloading = false
var last_attempt = -1000.0
func _ready():
	request_node = HTTPRequest.new()
	request_node.timeout = 15.0
	request_node.body_size_limit = 65536
	request_node.max_redirects = 4
	add_child(request_node)
	request_node.request_completed.connect(_completed)
	installer_request = HTTPRequest.new()
	installer_request.timeout = 300.0
	installer_request.body_size_limit = 536870912
	installer_request.max_redirects = 5
	add_child(installer_request)
	installer_request.request_completed.connect(_download_completed)
	check_timer = Timer.new()
	check_timer.wait_time = CHECK_SECONDS
	check_timer.timeout.connect(check_now)
	add_child(check_timer)
	check_timer.start()
	call_deferred("check_now")
func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready():
		if Time.get_ticks_msec()/1000.0 - last_attempt >= 60.0:
			check_now()
func check_now():
	if busy or downloading or not installer_path.is_empty() or not is_instance_valid(request_node):
		return
	last_attempt = Time.get_ticks_msec()/1000.0
	var endpoint = str(ProjectSettings.get_setting("global_dominion/update_manifest_url", "")).strip_edges()
	if endpoint != RELEASE_ROOT + "latest/download/manifest.json":
		status_changed.emit("Updates not configured for this preview.", "")
		return
	busy = true
	status_changed.emit("Checking for updates…", download_url)
	var error = request_node.request(endpoint, ["Accept: application/json", "Cache-Control: no-cache"])
	if error != OK:
		busy = false
		status_changed.emit("Update check unavailable. You can keep playing.", download_url)
func valid_sha(value: String) -> bool:
	if value.length() != 64:
		return false
	for c in value:
		if not "0123456789abcdef".contains(c):
			return false
	return true
func _completed(result, code, _headers, body):
	busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		status_changed.emit("Update service unavailable. You can keep playing.", download_url)
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	var platform = "android" if OS.get_name() == "Android" else "windows" if OS.get_name() == "Windows" else ""
	if not parsed is Dictionary or platform.is_empty() or not parsed.get(platform) is Dictionary:
		status_changed.emit("No release for this platform yet.", download_url)
		return
	var release = parsed[platform]
	var build = release.get("build", -1)
	var version = str(release.get("version", ""))
	var url = str(release.get("url", ""))
	var hash = str(release.get("sha256", "")).to_lower()
	var expected_file = "/GlobalDominion-Setup.exe" if platform == "windows" else "/GlobalDominion.apk"
	if not (build is int or build is float) or build < 1 or build != floor(build) or version.is_empty() or version.length() > 32 or not url.begins_with(RELEASE_ROOT + "download/") or not url.ends_with(expected_file) or not valid_sha(hash):
		status_changed.emit("Invalid release manifest.", download_url)
		return
	if int(build) > BUILD:
		download_url = url
		checksum = hash
		status_changed.emit("Update available: " + version, download_url)
	else:
		download_url = ""
		checksum = ""
		status_changed.emit("Version " + VERSION + " is up to date.", "")
func begin_download():
	if downloading or busy or download_url.is_empty() or not installer_path.is_empty():
		return
	if OS.get_name() != "Windows":
		OS.shell_open(download_url)
		return
	if not valid_sha(checksum):
		status_changed.emit("Update checksum unavailable.", download_url)
		return
	downloading = true
	var file = ProjectSettings.globalize_path("user://GlobalDominion-update.exe")
	installer_request.download_file = file
	status_changed.emit("Downloading update. You can keep playing.", download_url)
	if installer_request.request(download_url) != OK:
		downloading = false
		status_changed.emit("Download could not start. Try again.", download_url)
func _download_completed(result, code, _headers, _body):
	downloading = false
	var file = installer_request.download_file
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or FileAccess.get_sha256(file).to_lower() != checksum:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
		status_changed.emit("Update download or checksum failed. Try again.", download_url)
		return
	installer_path = file
	status_changed.emit("Update verified. Select Install update to upgrade and restart.", download_url)
func launch_installer() -> bool:
	if OS.get_name() != "Windows" or installer_path.is_empty() or not valid_sha(checksum):
		return false
	if FileAccess.get_sha256(installer_path).to_lower() != checksum:
		installer_path = ""
		status_changed.emit("Update file changed. Download again.", download_url)
		return false
	# Inno Setup retains its AppId and installation directory, so it upgrades in place.
	var pid = OS.create_process(installer_path, PackedStringArray(["/CLOSEAPPLICATIONS", "/NORESTART"]))
	if pid < 0:
		status_changed.emit("Installer could not start. Try again.", download_url)
		return false
	return true
