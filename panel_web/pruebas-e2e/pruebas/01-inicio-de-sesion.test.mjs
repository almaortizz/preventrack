import { after, before, describe, it } from 'node:test'
import assert from 'node:assert/strict'
import {
  ADMIN,
  PREVENTISTA,
  abrirNavegador,
  esperarTexto,
  iniciarSesion,
} from '../apoyo.mjs'

describe('Inicio de sesión en el panel', () => {
  let driver

  before(async () => {
    driver = await abrirNavegador()
  })
  after(async () => {
    await driver?.quit()
  })

  it('Con una contraseña incorrecta aparece el mensaje de error', async () => {
    await iniciarSesion(driver, { usuario: ADMIN.usuario, password: 'Incorrecta#1' })

    const error = await esperarTexto(driver, 'p.text-red-600', 'credenciales')
    assert.match(error, /credenciales no son correctas/i)
    assert.match(await driver.getCurrentUrl(), /\/login$/)
  })

  it('Un preventista no puede entrar: "Este panel es solo para administradores"', async () => {
    await iniciarSesion(driver, PREVENTISTA)

    await esperarTexto(driver, 'p.text-red-600', 'Este panel es solo para administradores')
    assert.match(await driver.getCurrentUrl(), /\/login$/)
  })

  it('El administrador inicia sesión y llega al Inicio del panel', async () => {
    await iniciarSesion(driver, ADMIN)

    await esperarTexto(driver, 'h1', 'Dashboard')
    assert.doesNotMatch(await driver.getCurrentUrl(), /\/login$/)
  })
})
