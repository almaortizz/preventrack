import { after, before, describe, it } from 'node:test'
import assert from 'node:assert/strict'
import {
  By,
  abrirNavegador,
  aceptarCuadro,
  clicEnBoton,
  entrarComoAdministrador,
  esperarFilaConTexto,
  esperarTexto,
  fechaEnDias,
  filaCon,
  ir,
  ponerFecha,
  textoEntrega,
} from '../apoyo.mjs'

describe('Pedidos: día de entrega y cancelación', () => {
  let driver
  const pedido = 'PED-E2E-0001'

  before(async () => {
    driver = await abrirNavegador()
    await entrarComoAdministrador(driver)
    await ir(driver, '/ventas')
  })
  after(async () => {
    await driver?.quit()
  })

  it('La lista de ventas muestra el día de entrega programado', async () => {
    // La base de prueba lo programa para mañana
    await esperarFilaConTexto(driver, pedido, textoEntrega(fechaEnDias(1)))
  })

  it('La oficina cambia el día de entrega desde "Detalles"', async () => {
    const nuevaFecha = fechaEnDias(3)

    await clicEnBoton(driver, 'Detalles', pedido)
    const campoFecha = await driver.findElement(By.css('input[aria-label="Nueva fecha de entrega"]'))
    await ponerFecha(driver, campoFecha, nuevaFecha)
    await clicEnBoton(driver, 'Cambiar fecha')

    // El detalle y la lista muestran la fecha nueva
    await esperarTexto(driver, 'p', textoEntrega(nuevaFecha))
    await clicEnBoton(driver, 'Cerrar')
    await esperarFilaConTexto(driver, pedido, textoEntrega(nuevaFecha))
  })

  it('Cancela un pedido pendiente escribiendo el motivo y cambia a "Cancelado"', async () => {
    assert.match(await filaCon(driver, pedido), /Pendiente/)

    await clicEnBoton(driver, 'Cancelar', pedido)
    await aceptarCuadro(driver, 'Prueba automatizada con Selenium')

    // Un pedido cancelado ya no ofrece "Asignar entrega" ni "Cancelar"
    const fila = await esperarFilaConTexto(driver, pedido, 'Cancelado')
    assert.doesNotMatch(fila, /Asignar entrega/)
    assert.doesNotMatch(fila, /Cancelar/)
  })
})
