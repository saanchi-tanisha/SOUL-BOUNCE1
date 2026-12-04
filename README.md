**Soul Bounce** is a browser-based Godot Engine game featuring customized character accessories, distinct thematic audio-visuals for souls and reapers, and a high-performance WebAssembly runtime.

## Try it here: https://saanchi-tanisha.itch.io/soul-bounce


## Table of Contents
* [Features](#features)
* [Project Structure](#project-structure)
* [Getting Started](#getting-started)
* [Local Development](#local-development)
* [Configuration](#configuration)

## Features
* **WebAssembly Engine:** Built using Godot's web exporter for optimal frame rates and seamless execution inside modern web browsers[cite: 1].
* **Character Customization:** Tailor your player accessories while interacting with uniquely stylized, atmospheric reapers and souls.
* **Responsive Layout:** Includes automated canvas sizing and touch-action support for both desktop and mobile web environments[cite: 1].

## Project Structure
├── SOUL BOUNCE.html           # Main HTML bootstrap and runtime configuration
├── SOUL BOUNCE.js             # Godot WebAssembly initialization glue script
├── SOUL BOUNCE.wasm           # Compiled WebAssembly game binary (~37.9 MB)
├── SOUL BOUNCE.pck            # Packed game assets, scenes, and audio (~6.4 MB)
├── SOUL BOUNCE.png            # Game splash screen graphic
├── SOUL BOUNCE.icon.png       # Browser favicon
└── SOUL BOUNCE.apple-touch-icon.png # iOS home screen icon

Getting Started
To run the game locally, you need a modern web browser (Chrome, Firefox, Safari, or Edge) and a local static file server. Due to browser security policies regarding WebAssembly (.wasm), opening the HTML file directly via file:// will cause fetch errors.

Local Development
Clone or download this project folder to your local machine.




