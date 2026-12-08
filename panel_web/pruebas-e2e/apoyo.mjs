// Ayudantes para las pruebas con Selenium del panel web.
// Las direcciones las define ejecutar.mjs (panel y API DE PRUEBA, puertos
// 5174 y 8001), nunca las de desarrollo.
import { Builder, By, Key, until } from 'selenium-webdriver'
import chrome from 'selenium-webdriver/chrome.js'

export const PANEL = process.env.E2E_PANEL_URL ?? 'http://127.0.0.1:5174'
export const CONTRASENA = 'Prueba#2026'
export const ADMIN = { usuario: 'admin_e2e', password: CONTRASENA }
export const PREVENTISTA = { usuario: 'prev_e2e', password: CONTRASENA }

const ESPERA = 15000 // tiempo máximo para que aparezca algo (ms)

if (!process.env.E2E_PANEL_URL) {
  throw new Error('Ejecuta las pruebas con "npm run test:e2e" (prepara la base de prueba).')
}

/** Abre Chrome; sin ventana si se pidió con --sin-ventana */
export async function abrirNavegador() {
  const opciones = new chrome.Options().addArguments('--window-size=1400,900')
  if (process.env.E2E_SIN_VENTANA === '1') opciones.addArguments('--headless=new')
  return new Builder().forBrowser('chrome').setChromeOptions(opciones).build()
}

/** Abre una pantalla del panel, p. ej. "/productos" */
export async function ir(driver, ruta) {
  await driver.get(PANEL + ruta)
}

/** Escribe en un campo de React reemplazando lo que tenía */
export async function escribir(elemento, texto) {
  await elemento.sendKeys(Key.CONTROL, 'a')
  await elemento.sendKeys(Key.DELETE)
  await elemento.sendKeys(String(texto))
}

/** Llena el inicio de sesión y presiona "Ingresar" */
export async function iniciarSesion(driver, { usuario, password }) {
  await ir(driver, '/login')
  const campoUsuario = await driver.wait(until.elementLocated(By.css('input[type="text"]')), ESPERA)
  await escribir(campoUsuario, usuario)
  await escribir(await driver.findElement(By.css('input[type="password"]')), password)
  await clicEnBoton(driver, 'Ingresar')
}

/** Inicia sesión como administrador y espera el Inicio del panel */
export async function entrarComoAdministrador(driver) {
  await iniciarSesion(driver, ADMIN)
  await esperarTexto(driver, 'h1', 'Dashboard')
}

/**
 * Repite [buscar] hasta que regrese algo. Si React vuelve a dibujar la
 * pantalla mientras se revisa (el elemento "caduca"), simplemente se vuelve a
 * buscar en el siguiente intento.
 */
export async function esperarA(driver, buscar, mensaje) {
  return driver.wait(async () => {
    try {
      return await buscar()
    } catch (error) {
      if (error.name === 'StaleElementReferenceError') return false
      throw error
    }
  }, ESPERA, mensaje)
}

/** Espera un elemento (selector CSS) cuyo texto contenga el texto dado; regresa su texto */
export async function esperarTexto(driver, selector, texto) {
  return esperarA(driver, async () => {
    for (const el of await driver.findElements(By.css(selector))) {
      const contenido = await el.getText()
      if (contenido.includes(texto)) return contenido
    }
    return false
  }, `No apareció "${texto}" en ${selector}`)
}

/**
 * Clic en el botón con ese texto. [dentroDe] es el texto de la fila de la
 * tabla donde está el botón (si se indica).
 */
export async function clicEnBoton(driver, texto, dentroDe) {
  await esperarA(driver, async () => {
    const contenedor = dentroDe ? await filaActual(driver, dentroDe) : driver
    if (!contenedor) return false
    for (const b of await contenedor.findElements(By.css('button'))) {
      if ((await b.getText()).trim() === texto && (await b.isDisplayed())) {
        await b.click()
        return true
      }
    }
    return false
  }, `No se encontró el botón "${texto}"${dentroDe ? ` en la fila de "${dentroDe}"` : ''}`)
}

// Fila de una tabla que contiene el texto (sin esperar)
async function filaActual(driver, texto) {
  for (const fila of await driver.findElements(By.css('tbody tr'))) {
    if ((await fila.getText()).includes(texto)) return fila
  }
  return null
}

/** Campo de un formulario por el texto de su etiqueta (p. ej. "Nombre") */
export async function campo(driver, etiqueta) {
  const xpath =
    `//form//label[starts-with(normalize-space(), "${etiqueta}")]` +
    '/following-sibling::*[1]/descendant-or-self::*[self::input or self::select or self::textarea][1]'
  return driver.wait(until.elementLocated(By.xpath(xpath)), ESPERA)
}

/**
 * Elige una opción de una lista desplegable por su texto visible (espera a
 * que el panel termine de cargar las opciones)
 */
export async function elegir(driver, select, textoOpcion) {
  await esperarA(
    driver,
    async () => {
      const opciones = await select.findElements(
        By.xpath(`./option[normalize-space()="${textoOpcion}"]`),
      )
      if (!opciones.length) return false
      await opciones[0].click()
      return true
    },
    `No apareció la opción "${textoOpcion}"`,
  )
}

/** Texto de la fila de la tabla que contiene [texto] (espera a que aparezca) */
export async function filaCon(driver, texto) {
  return esperarA(
    driver,
    async () => {
      const fila = await filaActual(driver, texto)
      return fila ? await fila.getText() : false
    },
    `No apareció la fila con "${texto}"`,
  )
}

/** Espera a que la fila con [texto] muestre también [esperado]; regresa su texto */
export async function esperarFilaConTexto(driver, texto, esperado) {
  return esperarA(
    driver,
    async () => {
      for (const fila of await driver.findElements(By.css('tbody tr'))) {
        const contenido = await fila.getText()
        if (contenido.includes(texto) && contenido.includes(esperado)) return contenido
      }
      return false
    },
    `La fila con "${texto}" no llegó a mostrar "${esperado}"`,
  )
}

/**
 * Pone una fecha (AAAA-MM-DD) en un campo de tipo fecha. Escribirla con el
 * teclado depende del idioma de Chrome, así que se asigna directamente y se
 * avisa a React del cambio, como si la persona la hubiera elegido.
 */
export async function ponerFecha(driver, campoFecha, valor) {
  await driver.executeScript(
    `const [campo, valor] = arguments;
     const asignar = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
     asignar.call(campo, valor);
     campo.dispatchEvent(new Event('input', { bubbles: true }));`,
    campoFecha,
    valor,
  )
}

/** "2026-12-03" → "Jueves 03/12/2026" (igual que el panel y el ticket) */
export function textoEntrega(iso) {
  const dias = ['Domingo', 'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado']
  const [y, m, d] = iso.split('-').map(Number)
  const fecha = new Date(y, m - 1, d)
  return `${dias[fecha.getDay()]} ${String(d).padStart(2, '0')}/${String(m).padStart(2, '0')}/${y}`
}

/** Fecha local dentro de [dias] días, en formato AAAA-MM-DD */
export function fechaEnDias(dias) {
  const fecha = new Date()
  fecha.setDate(fecha.getDate() + dias)
  return `${fecha.getFullYear()}-${String(fecha.getMonth() + 1).padStart(2, '0')}-${String(fecha.getDate()).padStart(2, '0')}`
}

/** Acepta el cuadro de confirmación del navegador (y escribe, si es una pregunta) */
export async function aceptarCuadro(driver, texto) {
  await driver.wait(until.alertIsPresent(), ESPERA)
  const cuadro = await driver.switchTo().alert()
  if (texto !== undefined) await cuadro.sendKeys(texto)
  await cuadro.accept()
}

export { By }
