/**
 * ui-controller.js - Main UI controller for SayWhere web app
 *
 * Coordinates UI interactions, encoding/decoding, map updates, and state management.
 */

export class UIController {
  constructor(encoder, decoder, mapController, router) {
    this.encoder = encoder;
    this.decoder = decoder;
    this.mapController = mapController;
    this.router = router;

    // DOM elements (will be initialized in init())
    this.elements = {};
  }

  /**
   * Initialize UI controller and bind event handlers
   */
  init() {
    // Cache DOM elements
    this.cacheElements();

    // Bind event handlers
    this.bindEvents();

    // Listen for route changes
    this.router.onRouteChange((route) => {
      this.handleRouteChange(route);
    });

    // Handle initial route
    const currentRoute = this.router.getCurrentRoute();
    if (currentRoute) {
      this.handleRouteChange(currentRoute);
    }

    return this;
  }

  /**
   * Cache frequently used DOM elements
   */
  cacheElements() {
    this.elements = {
      // Input fields
      latInput: document.getElementById('latitude'),
      lonInput: document.getElementById('longitude'),
      phraseInput: document.getElementById('phrase'),
      precisionSlider: document.getElementById('precision'),
      precisionLabel: document.getElementById('precision-label'),
      includeChecksumCheckbox: document.getElementById('include-checksum'),

      // Altitude controls
      altitudeDetails: document.getElementById('altitude-details'),
      altitudeInput: document.getElementById('altitude'),
      altitudeStepSize: document.getElementById('altitude-step'),

      // Buttons
      encodeBtn: document.getElementById('encode-btn'),
      decodeBtn: document.getElementById('decode-btn'),
      useLocationBtn: document.getElementById('use-location-btn'),
      clearBtn: document.getElementById('clear-btn'),

      // Output display
      output: document.getElementById('output'),
      phrasesList: document.getElementById('phrases-list'),
      coordsDisplay: document.getElementById('coords-display'),
      errorDisplay: document.getElementById('error-display')
    };
  }

  /**
   * Bind event handlers to DOM elements
   */
  bindEvents() {
    // Encode button
    this.elements.encodeBtn?.addEventListener('click', () => {
      this.handleEncode();
    });

    // Decode button
    this.elements.decodeBtn?.addEventListener('click', () => {
      this.handleDecode();
    });

    // Clear button
    this.elements.clearBtn?.addEventListener('click', () => {
      this.handleClear();
    });

    // Use My Location button
    this.elements.useLocationBtn?.addEventListener('click', () => {
      this.handleUseLocation();
    });

    // Precision slider
    this.elements.precisionSlider?.addEventListener('input', (e) => {
      this.updatePrecisionLabel(parseInt(e.target.value));
    });

    // Phrase input - real-time validation
    this.elements.phraseInput?.addEventListener('input', (e) => {
      this.validatePhraseInput(e.target.value);
    });

    // Phrase input - decode on paste
    this.elements.phraseInput?.addEventListener('paste', (e) => {
      setTimeout(() => {
        this.handleDecode();
      }, 100);
    });

    // Map click handler
    this.mapController.onMapClick((lat, lon) => {
      this.handleMapClick(lat, lon);
    });

    // Enter key triggers encode/decode
    this.elements.latInput?.addEventListener('keypress', (e) => {
      if (e.key === 'Enter') this.handleEncode();
    });

    this.elements.lonInput?.addEventListener('keypress', (e) => {
      if (e.key === 'Enter') this.handleEncode();
    });

    this.elements.phraseInput?.addEventListener('keypress', (e) => {
      if (e.key === 'Enter') this.handleDecode();
    });
  }

  /**
   * Handle encode action
   */
  handleEncode() {
    try {
      // Clear previous errors
      this.clearError();

      // Get input values
      const lat = parseFloat(this.elements.latInput.value);
      const lon = parseFloat(this.elements.lonInput.value);
      const precision = parseInt(this.elements.precisionSlider.value);
      const altitude = this.getAltitude();
      const includeChecksum = this.elements.includeChecksumCheckbox?.checked || false;

      // Validate
      if (isNaN(lat) || isNaN(lon)) {
        throw new Error('Please enter valid latitude and longitude');
      }

      // Encode
      const result = this.encoder.encode(lat, lon, precision, altitude, 3.0, includeChecksum);

      // Display results
      this.displayEncodingResult(result);

      // Update map (use phrase without checksum for decoding, as we already have the coords)
      // Just use the original coordinates for the map
      const decoded = this.decoder.decode(result.phrases[precision - 1], altitude);
      this.mapController.setLocation(
        decoded.coordinates.latitude,
        decoded.coordinates.longitude,
        decoded.bounds,
        this.mapController.constructor.getZoomForPrecision(precision)
      );

      // Update URL with the encoded phrase
      const targetPhrase = includeChecksum && result.phrasesWithChecksum
        ? result.phrasesWithChecksum[precision - 1]
        : result.phrases[precision - 1];
      this.router.navigateToPhrase(targetPhrase, altitude, true);

    } catch (error) {
      this.showError(error.message);
    }
  }

  /**
   * Handle decode action
   */
  handleDecode() {
    try {
      // Clear previous errors
      this.clearError();

      // Get phrase
      const phrase = this.elements.phraseInput.value.trim().toLowerCase();

      if (!phrase) {
        return; // Don't show error for empty input
      }

      // Get altitude if specified
      const altitude = this.getAltitude();

      // Decode
      const result = this.decoder.decode(phrase, altitude);

      // Display results
      this.displayDecodingResult(result, phrase);

      // Update map
      this.mapController.setLocation(
        result.coordinates.latitude,
        result.coordinates.longitude,
        result.bounds
      );

      // Update URL
      this.router.navigateToPhrase(phrase, altitude, true);

    } catch (error) {
      this.showError(`Decoding error: ${error.message}`);
    }
  }

  /**
   * Handle clear action
   */
  handleClear() {
    // Clear inputs
    if (this.elements.latInput) this.elements.latInput.value = '';
    if (this.elements.lonInput) this.elements.lonInput.value = '';
    if (this.elements.phraseInput) this.elements.phraseInput.value = '';

    // Clear output
    if (this.elements.output) {
      this.elements.output.style.display = 'none';
    }

    // Clear map
    this.mapController.clear();

    // Clear error
    this.clearError();

    // Navigate to home
    this.router.navigateToHome(true);
  }

  /**
   * Handle Use My Location button
   */
  handleUseLocation() {
    if (!navigator.geolocation) {
      this.showError('Geolocation is not supported by your browser');
      return;
    }

    // Show loading state
    const btn = this.elements.useLocationBtn;
    const originalText = btn.textContent;
    btn.textContent = 'Getting location...';
    btn.disabled = true;

    navigator.geolocation.getCurrentPosition(
      (position) => {
        // Success
        const lat = position.coords.latitude;
        const lon = position.coords.longitude;

        // Fill inputs
        this.elements.latInput.value = lat.toFixed(6);
        this.elements.lonInput.value = lon.toFixed(6);

        // Auto-encode
        this.handleEncode();

        // Restore button
        btn.textContent = originalText;
        btn.disabled = false;
      },
      (error) => {
        // Error
        let message = 'Could not get your location';
        if (error.code === error.PERMISSION_DENIED) {
          message = 'Location permission denied. Please enter coordinates manually.';
        } else if (error.code === error.TIMEOUT) {
          message = 'Location request timed out. Please try again.';
        }

        this.showError(message);

        // Restore button
        btn.textContent = originalText;
        btn.disabled = false;
      },
      {
        timeout: 10000,
        maximumAge: 60000
      }
    );
  }

  /**
   * Handle map click
   */
  handleMapClick(lat, lon) {
    // Fill coordinate inputs
    this.elements.latInput.value = lat.toFixed(6);
    this.elements.lonInput.value = lon.toFixed(6);

    // Auto-encode
    this.handleEncode();
  }

  /**
   * Handle route changes from router
   */
  handleRouteChange(route) {
    if (route.type === 'phrase' && route.phrase) {
      // Decode phrase from URL
      this.elements.phraseInput.value = route.phrase;
      this.handleDecode();
    } else if (route.type === 'coords' && route.coords) {
      // Encode coords from URL
      this.elements.latInput.value = route.coords.lat.toFixed(6);
      this.elements.lonInput.value = route.coords.lon.toFixed(6);
      if (route.precision) {
        this.elements.precisionSlider.value = route.precision;
        this.updatePrecisionLabel(route.precision);
      }
      this.handleEncode();
    }
  }

  /**
   * Display encoding result
   */
  displayEncodingResult(result) {
    // Show output section
    this.elements.output.style.display = 'block';

    // Choose which phrases to display (with or without checksum)
    const phrasesToDisplay = result.phrasesWithChecksum || result.phrases;
    const useChecksum = result.checksumWord !== null;

    // Display hierarchical phrases
    this.elements.phrasesList.innerHTML = phrasesToDisplay.map((phrase, index) => {
      const precision = index + 1;
      const labels = ['Regional', 'Metro', 'Neighborhood', 'Street', 'Door', 'Precise'];
      const sizes = ['~630km', '~156km', '~610m', '~19m', '~5m', '~1.5m'];

      return `
        <article>
          <header>
            <strong>${precision} word${precision > 1 ? 's' : ''}</strong> - ${labels[index]} (${sizes[index]})
            ${useChecksum && precision > 1 ? '<span style="color: #2563eb; font-size: 0.9em;">✓ Checksum</span>' : ''}
          </header>
          <code class="phrase">${phrase}</code>
          <button class="copy-btn" data-phrase="${phrase}">Copy</button>
        </article>
      `;
    }).join('');

    // Bind copy buttons
    this.bindCopyButtons();

    // Display coordinates
    this.elements.coordsDisplay.innerHTML = `
      <dl>
        <dt>Latitude:</dt>
        <dd>${result.coordinates.latitude.toFixed(6)}°</dd>
        <dt>Longitude:</dt>
        <dd>${result.coordinates.longitude.toFixed(6)}°</dd>
        ${result.altitude ? `<dt>Altitude:</dt><dd>${result.altitude}m</dd>` : ''}
        <dt>Geohash:</dt>
        <dd><code>${result.geohash}</code></dd>
        ${useChecksum ? `<dt>Checksum:</dt><dd><code>${result.checksumWord}</code> (CRC-8)</dd>` : ''}
      </dl>
    `;
  }

  /**
   * Display decoding result
   */
  displayDecodingResult(result, phrase) {
    // Show output section
    this.elements.output.style.display = 'block';

    // Display phrase with checksum status
    const checksumStatus = result.hasChecksum
      ? `<p style="color: #2563eb;">✓ Checksum validated (${result.checksumAlgorithm}): <code>${result.checksumWord}</code></p>`
      : '';

    this.elements.phrasesList.innerHTML = `
      <article>
        <header><strong>Decoded Phrase</strong></header>
        <code class="phrase">${phrase}</code>
        <p>Precision: ${result.precisionLevel} word${result.precisionLevel > 1 ? 's' : ''}</p>
        ${checksumStatus}
      </article>
    `;

    // Display coordinates
    this.elements.coordsDisplay.innerHTML = `
      <dl>
        <dt>Latitude:</dt>
        <dd>${result.coordinates.latitude.toFixed(6)}°</dd>
        <dt>Longitude:</dt>
        <dd>${result.coordinates.longitude.toFixed(6)}°</dd>
        ${result.altitude ? `<dt>Altitude:</dt><dd>${result.altitude}m</dd>` : ''}
        <dt>Geohash:</dt>
        <dd><code>${result.geohash}</code></dd>
        <dt>Bounds:</dt>
        <dd>
          N: ${result.bounds.north.toFixed(6)}°<br>
          S: ${result.bounds.south.toFixed(6)}°<br>
          E: ${result.bounds.east.toFixed(6)}°<br>
          W: ${result.bounds.west.toFixed(6)}°
        </dd>
      </dl>
    `;
  }

  /**
   * Bind copy buttons
   */
  bindCopyButtons() {
    const copyButtons = document.querySelectorAll('.copy-btn');
    copyButtons.forEach(btn => {
      btn.addEventListener('click', (e) => {
        const phrase = e.target.dataset.phrase;
        this.copyToClipboard(phrase);
        e.target.textContent = 'Copied!';
        setTimeout(() => {
          e.target.textContent = 'Copy';
        }, 2000);
      });
    });
  }

  /**
   * Copy text to clipboard
   */
  async copyToClipboard(text) {
    try {
      await navigator.clipboard.writeText(text);
    } catch (error) {
      // Fallback for older browsers
      const textarea = document.createElement('textarea');
      textarea.value = text;
      document.body.appendChild(textarea);
      textarea.select();
      document.execCommand('copy');
      document.body.removeChild(textarea);
    }
  }

  /**
   * Get altitude value from input
   */
  getAltitude() {
    const altInput = this.elements.altitudeInput;
    if (!altInput) return null;

    const value = parseFloat(altInput.value);
    return isNaN(value) || value === 0 ? null : value;
  }

  /**
   * Update precision label
   */
  updatePrecisionLabel(precision) {
    const labels = [
      '1 word - Regional (~630km)',
      '2 words - Metro (~156km)',
      '3 words - Neighborhood (~610m)',
      '4 words - Street (~19m)',
      '5 words - Door (~5m)',
      '6 words - Precise (~1.5m)'
    ];

    if (this.elements.precisionLabel) {
      this.elements.precisionLabel.textContent = labels[precision - 1];
    }
  }

  /**
   * Validate phrase input (real-time)
   */
  validatePhraseInput(phrase) {
    if (!phrase) {
      this.clearError();
      return;
    }

    const validation = this.decoder.validatePhrase(phrase);
    if (!validation.valid && validation.errors.length > 0) {
      const error = validation.errors[0];
      // Show subtle validation hint, not full error
      // Full error shown only on decode attempt
    }
  }

  /**
   * Show error message
   */
  showError(message) {
    if (this.elements.errorDisplay) {
      this.elements.errorDisplay.textContent = message;
      this.elements.errorDisplay.style.display = 'block';
    }
  }

  /**
   * Clear error message
   */
  clearError() {
    if (this.elements.errorDisplay) {
      this.elements.errorDisplay.textContent = '';
      this.elements.errorDisplay.style.display = 'none';
    }
  }
}
