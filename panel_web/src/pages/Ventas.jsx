import { useEffect, useState } from 'react'
import client, { obtenerTodos } from '../api/client'
import Distancia from '../components/Distancia'
import Paginacion from '../components/Paginacion'

const ROL_COLABORADOR = 2

const ESTADO_STYLES = {
  pendiente: 'bg-yellow-100 text-yellow-700',
  en_ruta: 'bg-blue-100 text-blue-700',
  entregado: 'bg-green-100 text-green-700',
  cancelado: 'bg-red-100 text-red-700',
}

const ESTADO_LABEL = {
  pendiente: 'Pendiente',
  en_ruta: 'En ruta',
  entregado: 'Entregado',
  cancelado: 'Cancelado',
}

const emptyForm = {
  cliente_id: '',
  domicilio_id: '',
  preventista_vendedor_id: '',
  descuento: '',
  notas: '',
  fecha_entrega_programada: '',
}

function primerDiaDelMes() {
  const hoy = new Date()
  const primero = new Date(hoy.getFullYear(), hoy.getMonth(), 1)
  return primero.toISOString().slice(0, 10)
}

function hoyISO() {
  return new Date().toISOString().slice(0, 10)
}

const DIAS = ['Domingo', 'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado']

// "2026-12-03" → "Jueves 03/12/2026" (el día de entrega, como en el ticket)
function textoEntrega(valor) {
  if (!valor) return null
  const [y, m, d] = String(valor).slice(0, 10).split('-').map(Number)
  if (!y || !m || !d) return null
  const fecha = new Date(y, m - 1, d)
  return `${DIAS[fecha.getDay()]} ${String(d).padStart(2, '0')}/${String(m).padStart(2, '0')}/${y}`
}

// Fecha local en formato AAAA-MM-DD
function aISO(fecha) {
  return `${fecha.getFullYear()}-${String(fecha.getMonth() + 1).padStart(2, '0')}-${String(fecha.getDate()).padStart(2, '0')}`
}

// Siguiente día hábil (no se entrega en domingo), como en la app
function siguienteDiaHabilISO() {
  const dia = new Date()
  dia.setDate(dia.getDate() + 1)
  if (dia.getDay() === 0) dia.setDate(dia.getDate() + 1)
  return aISO(dia)
}

export default function Ventas() {
  const [ventas, setVentas] = useState([])
  const [clientes, setClientes] = useState([])
  const [productos, setProductos] = useState([])
  const [preventistas, setPreventistas] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  // Filtro de fechas (por defecto: mes actual)
  const [fechaInicio, setFechaInicio] = useState(primerDiaDelMes())
  const [fechaFin, setFechaFin] = useState(hoyISO())
  const [viendoHistorial, setViendoHistorial] = useState(false)
  const [exportando, setExportando] = useState(false)

  // Paginación (la API entrega 20 por página)
  const [pagina, setPagina] = useState(1)
  const [meta, setMeta] = useState(null)

  const [showForm, setShowForm] = useState(false)
  const [form, setForm] = useState(emptyForm)
  const [items, setItems] = useState([{ producto_id: '', cantidad: 1 }])
  const [formError, setFormError] = useState('')

  // Para asignar entrega
  const [asignando, setAsignando] = useState(null) // venta seleccionada
  const [entregaId, setEntregaId] = useState('')

  // Para agregar domicilio nuevo al vuelo
  const [nuevaDireccion, setNuevaDireccion] = useState('')
  const [guardandoDireccion, setGuardandoDireccion] = useState(false)

  // Ver detalles (GPS y control anti-fraude)
  const [detalleAbierto, setDetalleAbierto] = useState(null)

  function cargar() {
    setLoading(true)
    const params = { page: pagina }
    if (!viendoHistorial) {
      if (fechaInicio) params.fecha_inicio = fechaInicio
      if (fechaFin) params.fecha_fin = fechaFin
    }
    client
      .get('/ventas', { params })
      .then((res) => {
        setVentas(res.data.data ?? [])
        setMeta(res.data)
      })
      .catch(() => setError('No se pudo cargar la lista de pedidos.'))
      .finally(() => setLoading(false))
  }

  function cargarCatalogos() {
    // Para pedidos nuevos solo clientes activos (todas las páginas)
    obtenerTodos('/clientes').then((todos) =>
      setClientes(todos.filter((c) => c.estado === 'activo')),
    )
    obtenerTodos('/productos').then(setProductos)
    obtenerTodos('/usuarios').then((todos) =>
      setPreventistas(
        todos.filter((u) => u.rol_id === ROL_COLABORADOR && u.estado === 'activo'),
      ),
    )
  }

  useEffect(() => {
    cargarCatalogos()
  }, [])

  useEffect(() => {
    cargar()
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [fechaInicio, fechaFin, viendoHistorial, pagina])

  // Al cambiar el filtro se regresa a la primera página
  function cambiarFechaInicio(valor) {
    setFechaInicio(valor)
    setPagina(1)
  }

  function cambiarFechaFin(valor) {
    setFechaFin(valor)
    setPagina(1)
  }

  function verHistorialCompleto() {
    setViendoHistorial(true)
    setPagina(1)
  }

  function volverAlMesActual() {
    setFechaInicio(primerDiaDelMes())
    setFechaFin(hoyISO())
    setViendoHistorial(false)
    setPagina(1)
  }

  async function exportarExcel() {
    setExportando(true)
    try {
      const params = {}
      if (!viendoHistorial) {
        if (fechaInicio) params.fecha_inicio = fechaInicio
        if (fechaFin) params.fecha_fin = fechaFin
      }
      const res = await client.get('/reportes/ventas', {
        params,
        responseType: 'blob',
      })
      const nombreArchivo =
        res.headers['content-disposition']?.match(/filename="?([^"]+)"?/)?.[1] ||
        'reporte_ventas.xlsx'
      const blobUrl = window.URL.createObjectURL(new Blob([res.data]))
      const enlace = document.createElement('a')
      enlace.href = blobUrl
      enlace.download = nombreArchivo
      document.body.appendChild(enlace)
      enlace.click()
      enlace.remove()
      window.URL.revokeObjectURL(blobUrl)
    } catch {
      alert('No se pudo exportar el reporte.')
    } finally {
      setExportando(false)
    }
  }

  const clienteSeleccionado = clientes.find((c) => c.id === Number(form.cliente_id))

  function abrirNuevo() {
    setForm({ ...emptyForm, fecha_entrega_programada: siguienteDiaHabilISO() })
    setItems([{ producto_id: '', cantidad: 1, tipo_precio: 1 }])
    setNuevaDireccion('')
    setFormError('')
    setShowForm(true)
  }

  function actualizarItem(index, campo, valor) {
    setItems((prev) =>
      prev.map((it, i) => (i === index ? { ...it, [campo]: valor } : it)),
    )
  }

  function agregarItem() {
    setItems((prev) => [...prev, { producto_id: '', cantidad: 1, tipo_precio: 1 }])
  }

  function quitarItem(index) {
    setItems((prev) => prev.filter((_, i) => i !== index))
  }

  // Precio del producto según el tipo elegido (1, 2 o 3). Si no tiene ese
  // precio definido, se usa el Precio 1.
  function precioDe(p, tipo) {
    const t = Number(tipo)
    const valor = t === 2 ? p.precio_2 : t === 3 ? p.precio_3 : p.precio_venta
    return Number(valor ?? p.precio_venta)
  }

  function totalEstimado() {
    return items.reduce((acc, it) => {
      const p = productos.find((p) => p.id === Number(it.producto_id))
      if (!p) return acc
      return acc + precioDe(p, it.tipo_precio) * Number(it.cantidad || 0)
    }, 0)
  }

  async function agregarDireccionRapida() {
    if (!nuevaDireccion.trim() || !form.cliente_id) return
    setGuardandoDireccion(true)
    try {
      const res = await client.post(`/clientes/${form.cliente_id}/domicilios`, {
        direccion: nuevaDireccion.trim(),
        es_principal: true,
      })
      setNuevaDireccion('')
      const clienteActualizado = await client.get(`/clientes/${form.cliente_id}`)
      setClientes((prev) =>
        prev.map((c) => (c.id === Number(form.cliente_id) ? clienteActualizado.data : c)),
      )
      setForm((f) => ({ ...f, domicilio_id: String(res.data.id) }))
    } catch {
      setFormError('No se pudo guardar la dirección.')
    } finally {
      setGuardandoDireccion(false)
    }
  }

  async function guardar(e) {
    e.preventDefault()
    setFormError('')

    const productosValidos = items
      .filter((it) => it.producto_id && Number(it.cantidad) > 0)
      .map((it) => ({
        producto_id: Number(it.producto_id),
        cantidad: Number(it.cantidad),
        tipo_precio: Number(it.tipo_precio) || 1,
      }))

    if (!form.domicilio_id) {
      setFormError('Selecciona o agrega una dirección de entrega.')
      return
    }
    if (!productosValidos.length) {
      setFormError('Agrega al menos un producto.')
      return
    }

    try {
      await client.post('/ventas', {
        domicilio_id: Number(form.domicilio_id),
        preventista_vendedor_id: Number(form.preventista_vendedor_id),
        descuento: form.descuento ? Number(form.descuento) : 0,
        notas: form.notas || null,
        fecha_entrega_programada: form.fecha_entrega_programada || null,
        productos: productosValidos,
      })
      setShowForm(false)
      cargar()
    } catch (err) {
      setFormError(
        err.response?.data?.message || 'Ocurrió un error al registrar el pedido.',
      )
    }
  }

  function abrirAsignar(venta) {
    setAsignando(venta)
    setEntregaId('')
  }

  async function confirmarAsignacion() {
    if (!entregaId) return
    try {
      await client.post(`/ventas/${asignando.id}/asignar-entrega`, {
        preventista_entrega_id: Number(entregaId),
      })
      setAsignando(null)
      cargar()
    } catch {
      alert('No se pudo asignar la entrega.')
    }
  }

  async function marcarEntregado(venta) {
    if (!confirm(`¿Marcar el pedido ${venta.numero_orden} como entregado?`)) return
    try {
      await client.post(`/ventas/${venta.id}/marcar-entregado`)
      cargar()
    } catch {
      alert('No se pudo marcar como entregado.')
    }
  }

  async function cancelar(venta) {
    const motivo = prompt(`Motivo de cancelación del pedido ${venta.numero_orden}:`)
    if (motivo === null) return
    try {
      await client.post(`/ventas/${venta.id}/cancelar`, { motivo_cancelacion: motivo })
      cargar()
    } catch {
      alert('No se pudo cancelar el pedido.')
    }
  }


  // Se muestra de inmediato y se completa con el detalle (distancias GPS)
  async function abrirDetalle(venta) {
    setDetalleAbierto(venta)
    try {
      const res = await client.get(`/ventas/${venta.id}`)
      setDetalleAbierto(res.data)
    } catch {
      // se queda con los datos de la lista
    }
  }

  function cerrarDetalle() {
    setDetalleAbierto(null)
    setNuevaFechaEntrega('')
  }

  // Cambiar el día de entrega desde la oficina (pendientes y en ruta)
  const [nuevaFechaEntrega, setNuevaFechaEntrega] = useState('')
  const [guardandoFecha, setGuardandoFecha] = useState(false)

  async function guardarFechaEntrega() {
    if (!nuevaFechaEntrega || !detalleAbierto) return
    setGuardandoFecha(true)
    try {
      await client.post(`/ventas/${detalleAbierto.id}/fecha-entrega`, {
        fecha_entrega_programada: nuevaFechaEntrega,
      })
      setDetalleAbierto((d) => ({ ...d, fecha_entrega_programada: nuevaFechaEntrega }))
      setNuevaFechaEntrega('')
      cargar()
    } catch (err) {
      alert(err.response?.data?.message || 'No se pudo cambiar la fecha de entrega.')
    } finally {
      setGuardandoFecha(false)
    }
  }

  function formatearDuracion(segundos) {
    if (segundos == null || isNaN(segundos)) return '—'
    if (segundos < 60) return `${Math.round(segundos)} seg`
    const minutos = Math.floor(segundos / 60)
    const resto = Math.round(segundos % 60)
    return `${minutos} min ${resto} seg`
  }

  function calcularDuracionCreacion(venta) {
    if (!venta.fecha_inicio_creacion || !venta.fecha_fin_creacion) return null
    const inicio = new Date(venta.fecha_inicio_creacion)
    const fin = new Date(venta.fecha_fin_creacion)
    const segundos = (fin - inicio) / 1000
    return segundos >= 0 ? segundos : null
  }

  async function imprimirRemisionPdf(venta) {
    try {
      const res = await client.get(`/ventas/${venta.id}/remision`, {
        responseType: 'blob',
      })
      const blobUrl = window.URL.createObjectURL(
        new Blob([res.data], { type: 'application/pdf' }),
      )
      window.open(blobUrl, '_blank')
    } catch {
      alert('No se pudo generar la remisión en PDF.')
    }
  }

  async function descargarRemisionExcel(venta) {
    try {
      const res = await client.get(`/ventas/${venta.id}/remision-excel`, {
        responseType: 'blob',
      })
      const nombreArchivo =
        res.headers['content-disposition']?.match(/filename="?([^"]+)"?/)?.[1] ||
        `remision_${venta.numero_orden}.xlsx`
      const blobUrl = window.URL.createObjectURL(new Blob([res.data]))
      const enlace = document.createElement('a')
      enlace.href = blobUrl
      enlace.download = nombreArchivo
      document.body.appendChild(enlace)
      enlace.click()
      enlace.remove()
      window.URL.revokeObjectURL(blobUrl)
    } catch {
      alert('No se pudo generar la remisión en Excel.')
    }
  }

  return (
    <div>
      <div className="flex items-center justify-between mb-4">
        <h1 className="text-2xl font-bold text-neutral-800">Ventas</h1>
        <button
          onClick={abrirNuevo}
          className="bg-primary text-white text-sm font-semibold px-4 py-2 rounded-lg hover:bg-primary/90"
        >
          + Nuevo pedido
        </button>
      </div>

      <div className="bg-white rounded-xl shadow-sm border border-neutral-100 p-4 mb-4 flex flex-wrap items-end gap-3">
        {!viendoHistorial && (
          <>
            <div>
              <label className="block text-xs font-medium text-neutral-600 mb-1">Desde</label>
              <input
                type="date"
                value={fechaInicio}
                onChange={(e) => cambiarFechaInicio(e.target.value)}
                className="rounded-lg border border-neutral-200 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-secondary"
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-neutral-600 mb-1">Hasta</label>
              <input
                type="date"
                value={fechaFin}
                onChange={(e) => cambiarFechaFin(e.target.value)}
                className="rounded-lg border border-neutral-200 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-secondary"
              />
            </div>
          </>
        )}

        {viendoHistorial ? (
          <button
            onClick={volverAlMesActual}
            className="text-secondary text-sm font-semibold hover:underline"
          >
            ← Volver al mes actual
          </button>
        ) : (
          <button
            onClick={verHistorialCompleto}
            className="text-secondary text-sm font-semibold hover:underline"
          >
            Ver historial completo
          </button>
        )}

        <div className="flex-1" />

        <button
          onClick={exportarExcel}
          disabled={exportando}
          className="bg-secondary text-white text-sm font-semibold px-4 py-2 rounded-lg hover:bg-secondary/90 disabled:opacity-50"
        >
          {exportando ? 'Exportando...' : '⬇ Exportar a Excel'}
        </button>
      </div>

      {viendoHistorial && (
        <p className="text-xs text-neutral-400 mb-3">
          Mostrando el historial completo (todas las fechas).
        </p>
      )}

      {error && <p className="text-red-600 text-sm mb-4">{error}</p>}

      <div className="bg-white rounded-xl shadow-sm border border-neutral-100 overflow-x-auto">
        <table className="w-full text-sm">
          <thead>
            <tr className="text-left text-neutral-400 border-b border-neutral-100">
              <th className="px-4 py-3">Orden</th>
              <th className="px-4 py-3">Cliente</th>
              <th className="px-4 py-3">Vendedor</th>
              <th className="px-4 py-3">Total</th>
              <th className="px-4 py-3">Estado</th>
              <th className="px-4 py-3">Fecha</th>
              <th className="px-4 py-3">Entrega</th>
              <th className="px-4 py-3"></th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr>
                <td colSpan={8} className="px-4 py-6 text-center text-neutral-400">
                  Cargando...
                </td>
              </tr>
            ) : ventas.length ? (
              ventas.map((v) => (
                <tr key={v.id} className="border-b border-neutral-50 last:border-0">
                  <td className="px-4 py-3 font-medium">{v.numero_orden}</td>
                  <td className="px-4 py-3">
                    {v.domicilio?.cliente?.nombre_negocio || '—'}
                  </td>
                  <td className="px-4 py-3">
                    {v.vendedor ? `${v.vendedor.nombre} ${v.vendedor.apellidos}` : '—'}
                  </td>
                  <td className="px-4 py-3">${Number(v.total).toFixed(2)}</td>
                  <td className="px-4 py-3">
                    <span
                      className={`inline-block px-2 py-1 rounded-full text-xs font-semibold ${
                        ESTADO_STYLES[v.estado] || 'bg-neutral-100 text-neutral-600'
                      }`}
                    >
                      {ESTADO_LABEL[v.estado] || v.estado}
                    </span>
                  </td>
                  <td className="px-4 py-3">
                    {new Date(v.fecha_hora).toLocaleDateString('es-MX')}
                  </td>
                  <td className="px-4 py-3">{textoEntrega(v.fecha_entrega_programada) || '—'}</td>
                  <td className="px-4 py-3 text-right space-x-3">
                    <button
                      onClick={() => abrirDetalle(v)}
                      className="text-neutral-600 font-medium hover:underline"
                    >
                      Detalles
                    </button>
                    <button
                      onClick={() => imprimirRemisionPdf(v)}
                      className="text-primary font-medium hover:underline"
                    >
                      Remisión (PDF)
                    </button>
                    <button
                      onClick={() => descargarRemisionExcel(v)}
                      className="text-primary font-medium hover:underline"
                    >
                      Remisión (Excel)
                    </button>
                    {v.estado === 'pendiente' && (
                      <>
                        <button
                          onClick={() => abrirAsignar(v)}
                          className="text-secondary font-medium hover:underline"
                        >
                          Asignar entrega
                        </button>
                        <button
                          onClick={() => cancelar(v)}
                          className="text-red-600 font-medium hover:underline"
                        >
                          Cancelar
                        </button>
                      </>
                    )}
                    {v.estado === 'en_ruta' && (
                      <>
                        <button
                          onClick={() => marcarEntregado(v)}
                          className="text-green-600 font-medium hover:underline"
                        >
                          Marcar entregado
                        </button>
                        <button
                          onClick={() => cancelar(v)}
                          className="text-red-600 font-medium hover:underline"
                        >
                          Cancelar
                        </button>
                      </>
                    )}
                  </td>
                </tr>
              ))
            ) : (
              <tr>
                <td colSpan={8} className="px-4 py-6 text-center text-neutral-400">
                  No hay pedidos registrados en este rango de fechas.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>

      <Paginacion meta={meta} onCambiar={setPagina} />

      {showForm && (
        <div className="fixed inset-0 bg-black/40 flex items-center justify-center px-4 z-50">
          <div className="bg-white rounded-2xl shadow-lg p-6 w-full max-w-lg max-h-[90vh] overflow-y-auto">
            <h2 className="text-lg font-bold text-primary mb-4">Nuevo pedido</h2>
            <form onSubmit={guardar} className="space-y-3">
              <div>
                <label className="block text-sm font-medium text-neutral-700 mb-1">Cliente</label>
                <select
                  value={form.cliente_id}
                  onChange={(e) => {
                    const id = e.target.value
                    // Selecciona sola la dirección principal (o la única) del cliente.
                    const cli = clientes.find((c) => c.id === Number(id))
                    const doms = cli?.domicilios || []
                    const elegido = doms.find((d) => d.es_principal) || doms[0]
                    setForm({
                      ...form,
                      cliente_id: id,
                      domicilio_id: elegido ? String(elegido.id) : '',
                    })
                  }}
                  className="w-full rounded-lg border border-neutral-200 px-3 py-2 focus:outline-none focus:ring-2 focus:ring-secondary"
                  required
                >
                  <option value="">Selecciona un cliente</option>
                  {clientes.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.nombre_negocio}
                    </option>
                  ))}
                </select>
              </div>

              {form.cliente_id && (
                <div>
                  <label className="block text-sm font-medium text-neutral-700 mb-1">
                    Dirección de entrega
                  </label>
                  <select
                    value={form.domicilio_id}
                    onChange={(e) => setForm({ ...form, domicilio_id: e.target.value })}
                    className="w-full rounded-lg border border-neutral-200 px-3 py-2 focus:outline-none focus:ring-2 focus:ring-secondary mb-2"
                  >
                    <option value="">Selecciona una dirección</option>
                    {(clienteSeleccionado?.domicilios || []).map((d) => (
                      <option key={d.id} value={d.id}>
                        {d.direccion}
                      </option>
                    ))}
                  </select>

                  <div className="flex gap-2">
                    <input
                      type="text"
                      value={nuevaDireccion}
                      onChange={(e) => setNuevaDireccion(e.target.value)}
                      placeholder="O escribe una dirección nueva"
                      className="flex-1 rounded-lg border border-neutral-200 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-secondary"
                    />
                    <button
                      type="button"
                      onClick={agregarDireccionRapida}
                      disabled={guardandoDireccion}
                      className="bg-secondary text-white text-sm font-semibold px-3 py-2 rounded-lg hover:bg-secondary/90 disabled:opacity-50"
                    >
                      Agregar
                    </button>
                  </div>
                </div>
              )}

              <div>
                <label className="block text-sm font-medium text-neutral-700 mb-1">Preventista vendedor</label>
                <select
                  value={form.preventista_vendedor_id}
                  onChange={(e) => setForm({ ...form, preventista_vendedor_id: e.target.value })}
                  className="w-full rounded-lg border border-neutral-200 px-3 py-2 focus:outline-none focus:ring-2 focus:ring-secondary"
                  required
                >
                  <option value="">Selecciona un preventista</option>
                  {preventistas.map((p) => (
                    <option key={p.id} value={p.id}>
                      {p.nombre} {p.apellidos}
                    </option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block text-sm font-medium text-neutral-700 mb-1">Productos</label>
                <div className="space-y-2">
                  {items.map((it, index) => (
                    <div key={index} className="flex gap-2 items-center">
                      <select
                        value={it.producto_id}
                        onChange={(e) => actualizarItem(index, 'producto_id', e.target.value)}
                        className="flex-1 rounded-lg border border-neutral-200 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-secondary"
                      >
                        <option value="">Producto</option>
                        {productos.map((p) => (
                          <option key={p.id} value={p.id}>
                            {p.nombre}
                          </option>
                        ))}
                      </select>
                      <select
                        value={it.tipo_precio ?? 1}
                        onChange={(e) => actualizarItem(index, 'tipo_precio', e.target.value)}
                        className="w-36 rounded-lg border border-neutral-200 px-2 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-secondary"
                        title="Precio a usar"
                      >
                        {[1, 2, 3].map((n) => {
                          const p = productos.find((x) => x.id === Number(it.producto_id))
                          return (
                            <option key={n} value={n}>
                              {p ? `P${n} $${precioDe(p, n).toFixed(2)}` : `Precio ${n}`}
                            </option>
                          )
                        })}
                      </select>
                      <input
                        type="number"
                        min="1"
                        value={it.cantidad}
                        onChange={(e) => actualizarItem(index, 'cantidad', e.target.value)}
                        className="w-20 rounded-lg border border-neutral-200 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-secondary"
                      />
                      {items.length > 1 && (
                        <button
                          type="button"
                          onClick={() => quitarItem(index)}
                          className="text-red-600 text-sm font-medium"
                        >
                          Quitar
                        </button>
                      )}
                    </div>
                  ))}
                </div>
                <button
                  type="button"
                  onClick={agregarItem}
                  className="mt-2 text-secondary text-sm font-semibold hover:underline"
                >
                  + Agregar producto
                </button>
              </div>

              <div>
                <label className="block text-sm font-medium text-neutral-700 mb-1">Entrega programada</label>
                <input
                  type="date"
                  value={form.fecha_entrega_programada}
                  min={hoyISO()}
                  onChange={(e) => setForm({ ...form, fecha_entrega_programada: e.target.value })}
                  className="w-full rounded-lg border border-neutral-200 px-3 py-2 focus:outline-none focus:ring-2 focus:ring-secondary"
                />
                {form.fecha_entrega_programada && (
                  <p className="text-xs text-neutral-400 mt-1">
                    {textoEntrega(form.fecha_entrega_programada)}
                  </p>
                )}
              </div>

              <div>
                <label className="block text-sm font-medium text-neutral-700 mb-1">Descuento</label>
                <input
                  type="number"
                  min="0"
                  step="0.01"
                  value={form.descuento}
                  onChange={(e) => setForm({ ...form, descuento: e.target.value })}
                  className="w-full rounded-lg border border-neutral-200 px-3 py-2 focus:outline-none focus:ring-2 focus:ring-secondary"
                />
              </div>

              <div>
                <label className="block text-sm font-medium text-neutral-700 mb-1">Notas</label>
                <textarea
                  value={form.notas}
                  onChange={(e) => setForm({ ...form, notas: e.target.value })}
                  className="w-full rounded-lg border border-neutral-200 px-3 py-2 focus:outline-none focus:ring-2 focus:ring-secondary"
                  rows={2}
                />
              </div>

              <div className="text-right text-sm font-semibold text-neutral-700">
                Total estimado: ${totalEstimado().toFixed(2)}
              </div>

              {formError && <p className="text-red-600 text-sm">{formError}</p>}

              <div className="flex justify-end gap-3 pt-2">
                <button
                  type="button"
                  onClick={() => setShowForm(false)}
                  className="px-4 py-2 rounded-lg text-neutral-600 hover:bg-neutral-100"
                >
                  Cancelar
                </button>
                <button
                  type="submit"
                  className="bg-primary text-white font-semibold px-4 py-2 rounded-lg hover:bg-primary/90"
                >
                  Registrar pedido
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {asignando && (
        <div className="fixed inset-0 bg-black/40 flex items-center justify-center px-4 z-50">
          <div className="bg-white rounded-2xl shadow-lg p-6 w-full max-w-sm">
            <h2 className="text-lg font-bold text-primary mb-4">
              Asignar entrega — {asignando.numero_orden}
            </h2>
            <select
              value={entregaId}
              onChange={(e) => setEntregaId(e.target.value)}
              className="w-full rounded-lg border border-neutral-200 px-3 py-2 mb-4 focus:outline-none focus:ring-2 focus:ring-secondary"
            >
              <option value="">Selecciona un preventista</option>
              {preventistas.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.nombre} {p.apellidos}
                </option>
              ))}
            </select>
            <div className="flex justify-end gap-3">
              <button
                onClick={() => setAsignando(null)}
                className="px-4 py-2 rounded-lg text-neutral-600 hover:bg-neutral-100"
              >
                Cancelar
              </button>
              <button
                onClick={confirmarAsignacion}
                className="bg-primary text-white font-semibold px-4 py-2 rounded-lg hover:bg-primary/90"
              >
                Confirmar
              </button>
            </div>
          </div>
        </div>
      )}

      {detalleAbierto && (
        <div className="fixed inset-0 bg-black/40 flex items-center justify-center px-4 z-50">
          <div className="bg-white rounded-2xl shadow-lg p-6 w-full max-w-md">
            <div className="flex items-center justify-between mb-4">
              <h2 className="text-lg font-bold text-primary">
                Detalles — {detalleAbierto.numero_orden}
              </h2>
              <button
                onClick={cerrarDetalle}
                className="text-neutral-400 hover:text-neutral-600 text-xl leading-none"
              >
                ×
              </button>
            </div>

            <div className="space-y-3 text-sm">
              <div>
                <p className="text-xs text-neutral-400">Cliente</p>
                <p className="font-medium text-neutral-800">
                  {detalleAbierto.domicilio?.cliente?.nombre_negocio || '—'}
                </p>
              </div>

              <div>
                <p className="text-xs text-neutral-400">Preventista vendedor</p>
                <p className="font-medium text-neutral-800">
                  {detalleAbierto.vendedor
                    ? `${detalleAbierto.vendedor.nombre} ${detalleAbierto.vendedor.apellidos}`
                    : '—'}
                </p>
              </div>


              <div className="border-t border-neutral-100 pt-3">
                <p className="text-xs text-neutral-400 mb-1">Entrega programada</p>
                <p className="font-medium text-neutral-800">
                  {textoEntrega(detalleAbierto.fecha_entrega_programada) || 'Sin fecha'}
                </p>
                {['pendiente', 'en_ruta'].includes(detalleAbierto.estado) && (
                  <div className="flex items-center gap-2 mt-2">
                    <input
                      type="date"
                      aria-label="Nueva fecha de entrega"
                      value={nuevaFechaEntrega}
                      min={String(detalleAbierto.fecha_hora ?? '').slice(0, 10) || undefined}
                      onChange={(e) => setNuevaFechaEntrega(e.target.value)}
                      className="rounded-lg border border-neutral-200 px-3 py-1.5 text-sm focus:outline-none focus:ring-2 focus:ring-secondary"
                    />
                    <button
                      type="button"
                      onClick={guardarFechaEntrega}
                      disabled={!nuevaFechaEntrega || guardandoFecha}
                      className="text-secondary text-sm font-semibold hover:underline disabled:opacity-40"
                    >
                      {guardandoFecha ? 'Guardando...' : 'Cambiar fecha'}
                    </button>
                  </div>
                )}
              </div>

              <div className="border-t border-neutral-100 pt-3">
                <p className="text-xs text-neutral-400 mb-2">Productos pedidos</p>
                <div className="space-y-1">
                  {(detalleAbierto.detalle || []).map((item) => (
                    <div key={item.id} className="flex items-center justify-between text-neutral-700">
                      <span>{item.cantidad} × {item.producto?.nombre || 'Producto'}</span>
                      <span className="font-medium">${Number(item.subtotal).toFixed(2)}</span>
                    </div>
                  ))}
                </div>
                <div className="flex items-center justify-between font-bold text-neutral-800 border-t border-neutral-100 mt-2 pt-2">
                  <span>Total</span>
                  <span>${Number(detalleAbierto.total).toFixed(2)}</span>
                </div>
              </div>

              <div className="border-t border-neutral-100 pt-3">
                <p className="text-xs text-neutral-400 mb-1">Ubicación GPS al crear el pedido</p>
                {detalleAbierto.latitud_registro && detalleAbierto.longitud_registro ? (
                  <>
                    <p className="font-medium text-neutral-800">
                      {Number(detalleAbierto.latitud_registro).toFixed(6)}, {Number(detalleAbierto.longitud_registro).toFixed(6)}
                    </p>
                    <a href={`https://www.openstreetmap.org/?mlat=${detalleAbierto.latitud_registro}&mlon=${detalleAbierto.longitud_registro}#map=17/${detalleAbierto.latitud_registro}/${detalleAbierto.longitud_registro}`} target="_blank" rel="noopener noreferrer" className="text-secondary text-xs font-semibold hover:underline">
                      Ver en el mapa →
                    </a>
                  </>
                ) : (
                  <p className="text-neutral-400 italic">Sin coordenadas registradas</p>
                )}
              </div>

              <div className="border-t border-neutral-100 pt-3">
                <p className="text-xs text-neutral-400 mb-1">Distancia al domicilio del cliente</p>
                <p className="text-neutral-600">
                  Al levantar el pedido:{' '}
                  <Distancia
                    metros={detalleAbierto.distancia_registro_m}
                    precision={detalleAbierto.precision_registro_m}
                  />
                </p>
                {(detalleAbierto.registros_gps || []).map((r) => (
                  <p key={r.id} className="text-neutral-600">
                    {r.tipo === 'entrega' ? 'Al entregar' : r.tipo === 'no_entregado' ? 'Al reportar no entregado' : r.tipo}
                    {' '}({new Date(r.created_at).toLocaleString('es-MX')}):{' '}
                    <Distancia metros={r.distancia_m} precision={r.precision_m} />
                  </p>
                ))}
              </div>

              <div className="border-t border-neutral-100 pt-3">
                <p className="text-xs text-neutral-400 mb-1">Control de tiempo (anti-fraude)</p>
                {detalleAbierto.fecha_inicio_creacion && detalleAbierto.fecha_fin_creacion ? (
                  <>
                    <p className="text-neutral-600">
                      Inicio: {new Date(detalleAbierto.fecha_inicio_creacion).toLocaleString('es-MX')}
                    </p>
                    <p className="text-neutral-600">
                      Fin: {new Date(detalleAbierto.fecha_fin_creacion).toLocaleString('es-MX')}
                    </p>
                    {(() => {
                      const duracion = calcularDuracionCreacion(detalleAbierto)
                      // Mismo criterio que la API (alertas anti-fraude): menos de 30 s
                      const sospechoso = duracion !== null && duracion < 30
                      return (
                        <p className={`font-semibold mt-1 ${sospechoso ? 'text-red-600' : 'text-neutral-800'}`}>
                          Duración: {formatearDuracion(duracion)}
                          {sospechoso && ' — ⚠ Sospechosamente rápido'}
                        </p>
                      )
                    })()}
                  </>
                ) : (
                  <p className="text-neutral-400 italic">Sin datos de control de tiempo</p>
                )}
              </div>

              {detalleAbierto.notas && (
                <div className="border-t border-neutral-100 pt-3">
                  <p className="text-xs text-neutral-400 mb-1">Notas</p>
                  <p className="text-neutral-700">{detalleAbierto.notas}</p>
                </div>
              )}

              {detalleAbierto.motivo_cancelacion && (
                <div className="border-t border-neutral-100 pt-3">
                  <p className="text-xs text-neutral-400 mb-1">Motivo de cancelación</p>
                  <p className="text-red-600">{detalleAbierto.motivo_cancelacion}</p>
                </div>
              )}
            </div>

            <div className="flex justify-end gap-3 pt-4">
              <button
                onClick={() => imprimirRemisionPdf(detalleAbierto)}
                className="bg-primary text-white text-sm font-semibold px-4 py-2 rounded-lg hover:bg-primary/90"
              >
                🖨 Remisión (PDF)
              </button>
              <button
                onClick={() => descargarRemisionExcel(detalleAbierto)}
                className="bg-secondary text-white text-sm font-semibold px-4 py-2 rounded-lg hover:bg-secondary/90"
              >
                ⬇ Remisión (Excel)
              </button>
              <button
                onClick={cerrarDetalle}
                className="px-4 py-2 rounded-lg text-neutral-600 hover:bg-neutral-100"
              >
                Cerrar
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}