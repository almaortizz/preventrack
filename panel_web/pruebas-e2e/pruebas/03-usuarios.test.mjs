import { after, before, describe, it } from 'node:test'
import assert from 'node:assert/strict'
import {
  abrirNavegador,
  campo,
  clicEnBoton,
  entrarComoAdministrador,
  escribir,
  esperarFilaConTexto,
  filaCon,
  ir,
} from '../apoyo.mjs'

describe('Usuarios (preventistas): alta, edición y bloqueo', () => {
  let driver
  const usuario = 'carlos_e2e'

  before(async () => {
    driver = await abrirNavegador()
    await entrarComoAdministrador(driver)
    await ir(driver, '/preventistas')
  })
  after(async () => {
    await driver?.quit()
  })

  it('Da de alta un preventista nuevo y aparece en la lista', async () => {
    await clicEnBoton(driver, '+ Nuevo preventista')
    await escribir(await campo(driver, 'Nombre'), 'Carlos')
    await escribir(await campo(driver, 'Apellidos'), 'Selenium Prueba')
    await escribir(await campo(driver, 'Teléfono'), '2221234567')
    await escribir(await campo(driver, 'Usuario'), usuario)
    await escribir(await campo(driver, 'Contraseña'), 'Selenium#2026')
    await clicEnBoton(driver, 'Guardar')

    const fila = await filaCon(driver, usuario)
    assert.match(fila, /Carlos Selenium Prueba/)
    assert.match(fila, /2221234567/)
    // El panel muestra el estado con la primera letra en mayúscula
    assert.match(fila, /\bActivo\b/)
  })

  it('Edita el teléfono del preventista', async () => {
    await clicEnBoton(driver, 'Editar', usuario)
    await escribir(await campo(driver, 'Teléfono'), '2229876543')
    await clicEnBoton(driver, 'Guardar')

    const fila = await esperarFilaConTexto(driver, usuario, '2229876543')
    assert.doesNotMatch(fila, /2221234567/)
  })

  it('Bloquea al preventista y su estado cambia a inactivo', async () => {
    await clicEnBoton(driver, 'Bloquear', usuario)

    const fila = await esperarFilaConTexto(driver, usuario, 'Desbloquear')
    assert.match(fila, /\bInactivo\b/)
  })
})
