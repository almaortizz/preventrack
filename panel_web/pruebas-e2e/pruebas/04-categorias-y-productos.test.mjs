import { after, before, describe, it } from 'node:test'
import assert from 'node:assert/strict'
import {
  abrirNavegador,
  campo,
  clicEnBoton,
  elegir,
  entrarComoAdministrador,
  escribir,
  esperarFilaConTexto,
  filaCon,
  ir,
} from '../apoyo.mjs'

describe('Categorías y productos: alta y edición', () => {
  let driver
  const categoria = 'Iluminación E2E'
  const codigo = 'E2E-002'

  before(async () => {
    driver = await abrirNavegador()
    await entrarComoAdministrador(driver)
  })
  after(async () => {
    await driver?.quit()
  })

  it('Da de alta una categoría y aparece en la lista', async () => {
    await ir(driver, '/categorias')
    await clicEnBoton(driver, '+ Nueva categoría')
    await escribir(await campo(driver, 'Nombre'), categoria)
    await escribir(await campo(driver, 'Descripción'), 'Focos y lámparas')
    await clicEnBoton(driver, 'Guardar')

    assert.match(await filaCon(driver, categoria), /Focos y lámparas/)
  })

  it('Edita la descripción de la categoría', async () => {
    await clicEnBoton(driver, 'Editar', categoria)
    await escribir(await campo(driver, 'Descripción'), 'Focos LED y lámparas')
    await clicEnBoton(driver, 'Guardar')

    await esperarFilaConTexto(driver, categoria, 'Focos LED y lámparas')
  })

  it('Da de alta un producto en esa categoría y aparece en la lista', async () => {
    await ir(driver, '/productos')
    await clicEnBoton(driver, '+ Nuevo producto')
    await escribir(await campo(driver, 'Código'), codigo)
    await escribir(await campo(driver, 'Nombre'), 'Foco Selenium')
    await elegir(driver, await campo(driver, 'Categoría'), categoria)
    await escribir(await campo(driver, 'Precio venta'), '55.50')
    await escribir(await campo(driver, 'Costo'), '30')
    await escribir(await campo(driver, 'Stock'), '12')
    await clicEnBoton(driver, 'Guardar')

    const fila = await filaCon(driver, codigo)
    assert.match(fila, /Foco Selenium/)
    assert.match(fila, /Iluminación E2E/)
    // La pantalla muestra el precio como llega de la base: "55.50" con
    // MariaDB y "55.5" con la base de prueba (SQLite). Se compara el valor.
    assert.match(fila, /\$55\.50?(?!\d)/)
  })

  it('Edita el precio del producto', async () => {
    await clicEnBoton(driver, 'Editar', codigo)
    await escribir(await campo(driver, 'Precio venta'), '80')
    await clicEnBoton(driver, 'Guardar')

    const fila = await esperarFilaConTexto(driver, codigo, '$80')
    assert.match(fila, /\$80(\.00?)?(?!\d)/)
    assert.doesNotMatch(fila, /\$55\.5/)
  })
})
