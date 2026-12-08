// Ejecuta las pruebas con Selenium del panel web contra una BASE DE PRUEBA.
//
//   npm run test:e2e                 (Chrome visible)
//   npm run test:e2e -- --sin-ventana (Chrome sin ventana, más rápido)
//
// Pasos: 1) reinicia la base de prueba (SQLite) con datos ficticios,
// 2) levanta la API de prueba (puerto 8001) y el panel de prueba (puerto 5174),
// 3) comprueba que la API de prueba usa ESA base, 4) corre las pruebas y
// 5) apaga los servidores. La base y los servidores de desarrollo no se tocan.
import { spawn, spawnSync } from 'node:child_process'
import { randomBytes } from 'node:crypto'
import { readdirSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const inicio = Date.now()
const aqui = dirname(fileURLToPath(import.meta.url))
const panelDir = resolve(aqui, '..')
const apiDir = resolve(aqui, '../../api_backend/preventrack_api')
const baseDePrueba = join(apiDir, 'database', 'pruebas_e2e.sqlite')

const PUERTO_API = 8001
const PUERTO_PANEL = 5174
const API = `http://127.0.0.1:${PUERTO_API}/api`
const PANEL = `http://127.0.0.1:${PUERTO_PANEL}`
const sinVentana = process.argv.includes('--sin-ventana')
const marca = 'e2e-' + randomBytes(6).toString('hex')

const procesos = []

function paso(texto) {
  console.log(`\n▶ ${texto}`)
}

function terminar(codigo) {
  for (const p of procesos) {
    // En Windows se cierra el proceso con sus hijos
    spawnSync('taskkill', ['/PID', String(p.pid), '/T', '/F'], { stdio: 'ignore' })
  }
  const segundos = ((Date.now() - inicio) / 1000).toFixed(1)
  console.log(`\nTiempo total de ejecución: ${segundos} s`)
  process.exit(codigo)
}

async function esperarRespuesta(url, nombre, segundos = 60) {
  const limite = Date.now() + segundos * 1000
  while (Date.now() < limite) {
    try {
      await fetch(url)
      return
    } catch {
      await new Promise((r) => setTimeout(r, 500))
    }
  }
  throw new Error(`${nombre} no respondió en ${url}`)
}

try {
  // 1) Base de prueba
  paso('Preparando la base de prueba (SQLite, datos ficticios)')
  const preparar = spawnSync('php', [join(aqui, 'preparar-base.php'), marca], {
    stdio: 'inherit',
  })
  if (preparar.status !== 0) throw new Error('No se pudo preparar la base de prueba.')

  // 2) API de prueba: servidor de PHP directo (php artisan serve ignora estas
  // variables y usaría la base de desarrollo), sin la configuración en caché
  paso(`Levantando la API de prueba en el puerto ${PUERTO_API}`)
  const api = spawn(
    'php',
    [
      '-S', `127.0.0.1:${PUERTO_API}`,
      '-t', '.',
      join(apiDir, 'vendor/laravel/framework/src/Illuminate/Foundation/resources/server.php'),
    ],
    {
      // Como "php artisan serve": el servidor arranca dentro de public/
      cwd: join(apiDir, 'public'),
      stdio: 'ignore',
      env: {
        ...process.env,
        APP_ENV: 'testing',
        DB_CONNECTION: 'sqlite',
        DB_DATABASE: baseDePrueba,
        DB_URL: '',
        APP_CONFIG_CACHE: join(apiDir, 'bootstrap/cache/config.pruebas-e2e.php'),
        APP_ROUTES_CACHE: join(apiDir, 'bootstrap/cache/routes.pruebas-e2e.php'),
        CACHE_STORE: 'array',
        SESSION_DRIVER: 'array',
        QUEUE_CONNECTION: 'sync',
      },
    },
  )
  procesos.push(api)
  await esperarRespuesta(`http://127.0.0.1:${PUERTO_API}/up`, 'La API de prueba')

  // 3) Candado: la API de prueba debe usar la base recién preparada (el
  // administrador de prueba lleva la marca de esta ejecución)
  paso('Comprobando que la API de prueba usa la base de prueba')
  const login = await fetch(`${API}/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ usuario: 'admin_e2e', password: 'Prueba#2026' }),
  })
  const cuerpo = await login.text()
  let datos = {}
  try {
    datos = JSON.parse(cuerpo)
  } catch {
    // se informa abajo
  }
  if (!login.ok || datos.usuario?.apellidos !== marca) {
    throw new Error(
      'DETENIDO: la API del puerto 8001 no está usando la base de prueba ' +
        `(respuesta ${login.status}: ${cuerpo.slice(0, 300)}).`,
    )
  }
  console.log('  ✔ La API de prueba usa la base de prueba')

  // Panel de prueba apuntando a la API de prueba (la variable tiene prioridad
  // sobre panel_web/.env.local, que no se modifica)
  paso(`Levantando el panel de prueba en el puerto ${PUERTO_PANEL}`)
  const panel = spawn(
    process.execPath,
    [join(panelDir, 'node_modules/vite/bin/vite.js'), '--host', '127.0.0.1', '--port', String(PUERTO_PANEL), '--strictPort'],
    { cwd: panelDir, stdio: 'ignore', env: { ...process.env, VITE_API_URL: API } },
  )
  procesos.push(panel)
  await esperarRespuesta(PANEL, 'El panel de prueba')

  // 4) Pruebas (una a la vez, en orden)
  paso(`Ejecutando las pruebas con Selenium (Chrome ${sinVentana ? 'sin ventana' : 'visible'})`)
  const carpeta = join(aqui, 'pruebas')
  const archivos = readdirSync(carpeta)
    .filter((a) => a.endsWith('.test.mjs'))
    .sort()
    .map((a) => join(carpeta, a))
  const pruebas = spawnSync(
    process.execPath,
    ['--test', '--test-concurrency=1', '--test-reporter=spec', ...archivos],
    {
      stdio: 'inherit',
      env: {
        ...process.env,
        E2E_PANEL_URL: PANEL,
        E2E_SIN_VENTANA: sinVentana ? '1' : '0',
      },
    },
  )

  terminar(pruebas.status ?? 1)
} catch (error) {
  console.error(`\n✖ ${error.message}`)
  terminar(1)
}
