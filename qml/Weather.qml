import QtQuick

// Turns the weather of one chosen city into a scene. Only asks while the listener uses weather scenes.
Item {
    id: weather
    // -1 until the first answer.
    property int kind: -1
    property bool snow: false
    property string label
    property string problem
    property bool busy: false
    readonly property bool wanted: prefs.sceneMode === 2 && prefs.spot !== ""
    visible: false
    function get(url, done) {
        const ask = new XMLHttpRequest();
        ask.onreadystatechange = () => {
            if (ask.readyState !== XMLHttpRequest.DONE) return;
            let answer = null;
            try { answer = JSON.parse(ask.responseText) } catch (e) {}
            done(ask.status === 200 ? answer : null);
        };
        ask.open("GET", url);
        ask.send();
    }
    function find(city) {
        const name = city.trim();
        if (!name) return;
        busy = true;
        problem = "";
        get("https://geocoding-api.open-meteo.com/v1/search?count=1&language=en&name=" + encodeURIComponent(name), answer => {
            busy = false;
            const hit = answer?.results?.[0];
            if (!hit) { problem = answer ? "No city with that name was found." : "The weather service couldn’t be reached."; return }
            prefs.city = [hit.name, hit.country].filter(Boolean).join(", ");
            prefs.spot = Number(hit.latitude).toFixed(2) + "," + Number(hit.longitude).toFixed(2);
            refresh();
        });
    }
    function refresh() {
        if (!wanted) return;
        const [lat, lon] = prefs.spot.split(",");
        get("https://api.open-meteo.com/v1/forecast?current=weather_code,is_day&latitude=" + lat + "&longitude=" + lon, answer => {
            const now = answer?.current;
            if (!now) { problem = "The weather service couldn’t be reached."; return }
            problem = "";
            read(now.weather_code, now.is_day === 1);
        });
    }
    // Codes of the World Meteorological Organization.
    function read(code, day) {
        const wet = (code >= 51 && code <= 67) || (code >= 80 && code <= 82) || code >= 95;
        snow = (code >= 71 && code <= 77) || code === 85 || code === 86;
        kind = wet ? 11 : snow ? 12 : code === 45 || code === 48 ? 13 : code <= 1 ? (day ? 4 : 10) : day ? 7 : 5;
        label = wet ? code >= 95 ? "Storm" : "Rain" : snow ? "Snow" : code === 45 || code === 48 ? "Fog" : code <= 1 ? day ? "Clear sky" : "Clear night" : "Clouds";
    }
    onWantedChanged: if (wanted) refresh()
    Component.onCompleted: refresh()
    Timer { interval: 1800000; repeat: true; running: weather.wanted; onTriggered: weather.refresh() }
}
