import { after, before, describe, it } from 'node:test'
import assert from 'node:assert/strict'
import { By, abrirNavegador, entrarComoAdministrador, esperarA } from '../apoyo.mjs'

describe('Inicio del panel (tarjetas de indicadores)', () => {
  let driver

  before(async () => {
    driver = await abrirNavegador()
    await entrarComoAdministrador(driver)
  })
  after(async () => {
    await driver?.quit()
  })

  // Tarjetas → valor con los datos ficticios de la base de prueba
  // (1 cliente, 1 producto y 1 pedido pendiente)
  async function tarjetas() {
    return esperarA(
      driver,
      async () => {
        const resultado = {}
        for (const tarjeta of await driver.findElements(By.css('div.grid > button'))) {
          const [titulo, valor] = (await tarjeta.getText()).split('\n')
          resultado[titulo] = valor
        }
        return resultado.Clientes && resultado.Clientes !== '—' ? resultado : false
      },
      'Las tarjetas no cargaron sus valores',
    )
  }

  it('Se muestran las 9 tarjetas de indicadores', async () => {
    const t = await tarjetas()

    assert.deepEqual(Object.keys(t), [
      'Ventas hoy',
      'Ventas de la semana',
      'Ventas del mes',
      'Pendientes',
      'En ruta',
      'Entregados hoy',
      'Cancelados hoy',
      'Clientes',
      'Productos',
    ])
  })

  it('Las tarjetas muestran los datos de la base de prueba', async () => {
    const t = await tarjetas()

    assert.equal(t.Clientes, '1')
    assert.equal(t.Productos, '1')
    assert.equal(t.Pendientes, '1')
    assert.equal(t['En ruta'], '0')
  })
})
