-- Plan de Vuelo: idioma. Los textos están en español; en inglés si el núcleo está en inglés.
local ADDON, ns = ...

local EN = {
    ["Punto de vuelo sin descubrir"] = "Undiscovered flight point",
    ["Habla con su maestro de vuelo para poder volar aquí."] = "Talk to its flight master to be able to fly here.",
    ["Tiempo de vuelo: %s"] = "Flight time: %s",
    ["Tiempo de vuelo: ~%s (calculado)"] = "Flight time: ~%s (estimated)",
    ["medido %d veces"] = "measured %d times",
    ["medido por la hermandad"] = "measured by the guild",
    ["Hacia %s"] = "To %s",
    ["Siguiente parada %s: %s"] = "Next stop %s: %s",
    ["vuelo de %s a %s: %s."] = "flight from %s to %s: %s.",
    ["Puntos de vuelo que faltan en el mapa: sí"] = "Missing flight points on the map: on",
    ["Puntos de vuelo que faltan en el mapa: no"] = "Missing flight points on the map: off",
    ["Pone en el mapa del mundo, con el icono del maestro de vuelo, los puntos de vuelo de tu facción que aún no has descubierto."] = "Shows on the world map, with the flight master icon, the flight points of your faction you haven't discovered yet.",
    ["Tiempos en el mapa de vuelo: sí"] = "Times on the flight map: on",
    ["Tiempos en el mapa de vuelo: no"] = "Times on the flight map: off",
    ["Al hablar con un maestro de vuelo, encima de cada destino sale cuánto se tarda."] = "When you talk to a flight master, how long it takes shows above each destination.",
    ["Cuenta atrás al volar: sí"] = "Countdown while flying: on",
    ["Cuenta atrás al volar: no"] = "Countdown while flying: off",
    ["Mientras vuelas, encima de tu personaje sale el tiempo que falta para llegar."] = "While flying, the time left to arrive shows above your character.",
    ["Mover la cuenta atrás"] = "Move the countdown",
    ["Enseña la cuenta atrás un momento para que la arrastres donde quieras. Vuelve a pulsar para fijarla."] = "Shows the countdown for a moment so you can drag it where you like. Press again to lock it.",
    ["Arrástrame"] = "Drag me",
    ["Puntos de vuelo conocidos: %d · por descubrir en tu facción: %d"] = "Known flight points: %d · still to discover for your faction: %d",
    ["Aún no sé qué puntos de vuelo tienes: habla con cualquier maestro de vuelo."] = "I don't know your flight points yet: talk to any flight master.",
    ["Vuelos medidos: %d (tuyos %d, de la hermandad %d)"] = "Measured flights: %d (yours %d, guild %d)",
    ["versión %s · puntos conocidos %d · vuelos medidos %d · mapa %s · tiempos %s · cuenta atrás %s"] = "version %s · known points %d · measured flights %d · map %s · times %s · countdown %s",
    ["sí"] = "on",
    ["no"] = "off",
    ["/kb vuelo · mapa · tiempos · cuenta · minimapa · mover · informe"] = "/kb vuelo · mapa · tiempos · cuenta · minimapa · mover · informe",
    ["punto de vuelo descubierto: %s."] = "flight point discovered: %s.",
    ["Opciones de Plan de Vuelo"] = "Flight Plan options",
    ["Puntos en el mapa"] = "Map points",
    ["Tiempos de vuelo"] = "Flight times",
    ["Cuenta atrás"] = "Countdown",
    ["Botón en el minimapa"] = "Minimap button",
    ["Mover cuenta atrás"] = "Move countdown",
    ["Puntos en el mapa: sí"] = "Map points: on",
    ["Puntos en el mapa: no"] = "Map points: off",
    ["Enseña la cuenta atrás para que la arrastres donde quieras. Al soltarla se queda fijada."] = "Shows the countdown so you can drag it where you like. It locks when you let go.",
    ["El hipogrifo del minimapa. Con Kaballaddon puedes abrirlo todo desde la caballa y quitar este botón."] = "The minimap hippogryph. With Kaballaddon you can open everything from the mackerel and hide this button.",
    ["|cffffd100Clic|r: su página en Kaballaddon.\n|cffffd100Clic derecho|r: puntos de vuelo en el mapa sí/no."] = "|cffffd100Click|r: its Kaballaddon page.\n|cffffd100Right-click|r: flight points on the map on/off.",
    ["calculado"] = "estimated",
}

function ns.L(text)
    if Kaballaddon and Kaballaddon.lang == "en" and text ~= nil then return EN[text] or text end
    return text
end
