import { after, before, describe, it } from 'node:test'
import assert from 'node:assert/strict'
import {
  abrirNavegador,
  aceptarCuadro,
  clicEnBoton,
  entrarComoAdministrador,
  esperarFilaConTexto,
  ir,
} from '../apoyo.mjs'

describe('Clientes: desactivar y activar', () => {
  let driver
  const cliente = 'Tienda Prueba E2E'

  before(async () => {
    driver = await abrirNavegador()
    await entrarComoAdministrador(driver)
    await ir(driver, '/clientes')
  })
  after(async () => {
    await driver?.quit()
  })

  it('Desactiva un cliente activo (con confirmación)', async () => {
    await clicEnBoton(driver, 'Desactivar', cliente)
    await aceptarCuadro(driver)

    const fila = await esperarFilaConTexto(driver, cliente, 'Activar')
    assert.doesNotMatch(fila, /Desactivar/)
  })

  it('Vuelve a activar el cliente', async () => {
    await clicEnBoton(driver, 'Activar', cliente)
    await aceptarCuadro(driver)

    await esperarFilaConTexto(driver, cliente, 'Desactivar')
  })
})
