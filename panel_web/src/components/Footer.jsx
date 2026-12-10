import { useState } from 'react'

const PESTANAS = [
  { id: 'aviso', label: 'Aviso de privacidad' },
  { id: 'terminos', label: 'Términos y condiciones' },
  { id: 'datos', label: 'Datos que se recaban' },
]

function Seccion({ titulo, children }) {
  return (
    <section>
      <h3 className="font-semibold text-neutral-800 mb-1">{titulo}</h3>
      {children}
    </section>
  )
}

function Lista({ items }) {
  return (
    <ul className="list-disc pl-5 space-y-1">
      {items.map((i) => (
        <li key={i}>{i}</li>
      ))}
    </ul>
  )
}

function Punto({ n, titulo, children }) {
  return (
    <p>
      <b>
        {n}. {titulo}:
      </b>{' '}
      {children}
    </p>
  )
}

// Mismo texto que el Aviso de privacidad de la app móvil (legal_screen.dart).
function Aviso() {
  return (
    <>
      <h3 className="font-bold text-neutral-800">Aviso de privacidad de Preventrack</h3>
      <p>
        <b>Responsable.</b> Distribuidora Bella Luz, con domicilio en Calle 95 Oriente #1015-2,
        Colonia Granjas Ejidales San Isidro, Puebla, Pue., es responsable del tratamiento de los
        datos personales que se recaban mediante la aplicación móvil y el panel web Preventrack,
        conforme a la Ley Federal de Protección de Datos Personales en Posesión de los
        Particulares, publicada en el Diario Oficial de la Federación el 20 de marzo de 2025.
      </p>
      <Seccion titulo="1. Datos personales que se recaban">
        <Lista
          items={[
            'De los usuarios (preventistas y administradores): nombre y apellidos, edad, teléfono, dirección, nombre de usuario y contraseña (guardada cifrada), información de la jornada laboral y datos de ubicación.',
            'De los clientes: nombre del negocio, propietario, razón social y RFC (si aplica), teléfono, zona, y dirección y ubicación de cada domicilio.',
          ]}
        />
      </Seccion>
      <Seccion titulo="2. Ubicación del preventista">
        <p>
          Mientras la jornada laboral está iniciada, la aplicación envía la ubicación del celular
          cada 90 segundos; en el servidor solo se conserva la última ubicación recibida. También
          se registra la ubicación al iniciar y terminar la jornada, al levantar pedidos y al
          registrar visitas y entregas. Fuera de la jornada, la aplicación no envía la ubicación y
          no funciona en segundo plano.
        </p>
      </Seccion>
      <Seccion titulo="3. Finalidades">
        <p>
          Los datos se utilizan para: gestionar clientes, rutas, pedidos y entregas; registrar la
          jornada laboral; mostrar al administrador la ubicación de los preventistas durante la
          jornada; calcular la distancia entre el lugar del registro y el domicilio del cliente;
          prevenir registros irregulares; calcular cuotas y comisiones, y enviar al cliente el
          ticket de su pedido por WhatsApp o impreso. Todas estas finalidades son necesarias para
          la operación del sistema. Los datos no se utilizan con fines publicitarios ni de
          mercadotecnia.
        </p>
      </Seccion>
      <Seccion titulo="4. Servicios de terceros">
        <p>
          Los datos se almacenan en un servidor de Oracle Cloud ubicado en México. Para mostrar
          mapas, buscar direcciones y trazar rutas, la aplicación envía coordenadas o direcciones
          a los servicios de OpenStreetMap, Nominatim y OSRM, sin datos que identifiquen a la
          persona. El envío de tickets por WhatsApp se realiza desde el celular del preventista.
          No se venden ni se transfieren datos personales a otras personas.
        </p>
      </Seccion>
      <Seccion titulo="5. Medidas de seguridad">
        <p>
          La comunicación entre la aplicación, el panel y el servidor se realiza mediante una
          conexión cifrada (HTTPS); las contraseñas se guardan cifradas, y cada usuario solo
          accede a las funciones y datos que corresponden a su rol.
        </p>
      </Seccion>
      <Seccion titulo="6. Derechos ARCO">
        <p>
          Usted puede acceder a sus datos, rectificarlos, cancelarlos u oponerse a su tratamiento,
          así como revocar su consentimiento, mediante una solicitud al correo
          angelo13467@gmail.com.
        </p>
      </Seccion>
      <Seccion titulo="7. Cambios al aviso">
        <p>
          Cualquier cambio a este aviso se dará a conocer en la aplicación y en el panel web.
        </p>
      </Seccion>
      <p className="text-neutral-500">Fecha de última actualización: diciembre de 2026.</p>
    </>
  )
}

// Mismo texto que los Términos y condiciones de la app móvil (legal_screen.dart).
function Terminos() {
  return (
    <>
      <h3 className="font-bold text-neutral-800">Términos y condiciones de uso</h3>
      <p>
        Al utilizar Preventrack, usted acepta los siguientes términos y condiciones. En este
        documento, "la Empresa" se refiere a Distribuidora Bella Luz.
      </p>
      <Punto n="1" titulo="Uso de la aplicación">
        Preventrack es un sistema de preventa y distribución comercial para uso exclusivo del
        personal autorizado por la Empresa.
      </Punto>
      <Punto n="2" titulo="Cuenta de usuario">
        Cada usuario recibe credenciales únicas de acceso y es responsable de mantenerlas en
        confidencialidad. No está permitido compartir cuentas. La Empresa puede bloquear una
        cuenta en cualquier momento; al hacerlo, se cierran las sesiones activas.
      </Punto>
      <Punto n="3" titulo="Obligaciones del usuario">
        Utilizar la aplicación únicamente para fines laborales autorizados, mantener actualizada
        su información, reportar cualquier uso no autorizado de su cuenta y no intentar acceder a
        funciones o datos que no correspondan a su rol.
      </Punto>
      <Punto n="4" titulo="Ubicación">
        La aplicación registra la ubicación del celular cada 90 segundos mientras la jornada
        laboral está iniciada, así como al iniciar y terminar la jornada, al levantar pedidos y al
        registrar visitas y entregas. El registro de la ubicación es un requisito para operar el
        sistema. Los detalles se describen en el aviso de privacidad.
      </Punto>
      <Punto n="5" titulo="Uso del sistema">
        Queda prohibido copiar, modificar o distribuir la aplicación o su contenido sin
        autorización de la Empresa.
      </Punto>
      <Punto n="6" titulo="Limitación de responsabilidad">
        La Empresa no será responsable por interrupciones del servicio, pérdida de datos por fallas
        técnicas o uso indebido de la aplicación por parte del usuario.
      </Punto>
      <Punto n="7" titulo="Jornada laboral">
        El registro de la jornada en la aplicación tiene validez como control de asistencia, y el
        usuario es responsable de registrar correctamente su inicio y fin. Si una jornada no se
        finaliza, el sistema la cierra automáticamente a las 9 horas de iniciada.
      </Punto>
      <Punto n="8" titulo="Modificaciones">
        La Empresa puede modificar estos términos; los cambios entrarán en vigor al publicarse en
        la aplicación.
      </Punto>
      <p className="text-neutral-500">Fecha de última actualización: diciembre de 2026.</p>
    </>
  )
}

function Datos() {
  return (
    <>
      <p>Esta es la información que Preventrack guarda para funcionar.</p>

      <Seccion titulo="1. Usuarios (administradores y preventistas)">
        <Lista
          items={[
            'Nombre y apellidos',
            'Edad',
            'Teléfono',
            'Dirección',
            'Usuario y contraseña (guardada cifrada)',
            'Color asignado (para identificarlo en el mapa)',
            'Aceptación de términos y su fecha',
          ]}
        />
      </Seccion>

      <Seccion titulo="2. Clientes">
        <Lista
          items={[
            'Folio',
            'Nombre del negocio',
            'Propietario',
            'Teléfono',
            'Zona',
            'Razón social y RFC (si aplica)',
            'Dirección, municipio y ubicación en el mapa (latitud y longitud)',
          ]}
        />
      </Seccion>

      <Seccion titulo="3. Operación">
        <Lista
          items={[
            'Pedidos y ventas: productos, cantidades, total, descuento, estado, fecha y quién vendió o entregó',
            'Cuotas de venta de cada preventista',
            'Rutas y visitas: paradas, orden y estado de cada una',
          ]}
        />
      </Seccion>

      <Seccion titulo="4. Ubicación del preventista">
        <Lista
          items={[
            'Ubicación al iniciar y al terminar la jornada',
            'Ubicación en vivo, cada 90 segundos, solo mientras la jornada está activa; en el servidor solo se conserva la última ubicación recibida',
            'Ubicación al registrar pedidos, visitas y entregas',
            'Hora de inicio y fin de la jornada',
          ]}
        />
      </Seccion>

      <Seccion titulo="5. Productos">
        <Lista items={['Código, nombre, precios (Precio 1, 2 y 3), stock, categoría e imagen']} />
      </Seccion>
    </>
  )
}

export default function Footer() {
  const [activa, setActiva] = useState(null) // 'aviso' | 'terminos' | 'datos' | null
  const cerrar = () => setActiva(null)

  return (
    <>
      <footer className="text-center py-5">
        <span className="inline-block border-t border-neutral-300 pt-3 px-2 text-sm text-neutral-500">
          © 2026 Sistema Web Preventrack ·{' '}
          <button
            type="button"
            onClick={() => setActiva('aviso')}
            className="text-secondary hover:underline"
          >
            Política de privacidad
          </button>
        </span>
      </footer>

      {activa && (
        <div
          className="fixed inset-0 bg-black/40 flex items-center justify-center z-50 p-4"
          onClick={cerrar}
        >
          <div
            className="bg-white rounded-xl shadow-xl w-full max-w-2xl max-h-[85vh] flex flex-col text-left"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="shrink-0 flex items-center justify-between px-6 py-4">
              <h2 className="text-lg font-bold text-primary">Privacidad</h2>
              <button
                type="button"
                onClick={cerrar}
                className="text-neutral-400 hover:text-neutral-700 text-xl leading-none"
                aria-label="Cerrar"
              >
                ✕
              </button>
            </div>

            <div className="shrink-0 flex gap-1 px-6 border-b border-neutral-100 overflow-x-auto">
              {PESTANAS.map((p) => (
                <button
                  key={p.id}
                  type="button"
                  onClick={() => setActiva(p.id)}
                  className={`px-4 py-2 text-sm font-medium border-b-2 -mb-px whitespace-nowrap ${
                    activa === p.id
                      ? 'border-secondary text-primary'
                      : 'border-transparent text-neutral-400 hover:text-neutral-700'
                  }`}
                >
                  {p.label}
                </button>
              ))}
            </div>

            <div className="flex-1 min-h-0 overflow-y-auto px-6 py-4 space-y-4 text-sm text-neutral-700">
              {activa === 'datos' ? <Datos /> : activa === 'terminos' ? <Terminos /> : <Aviso />}
            </div>

            <div className="shrink-0 px-6 py-3 border-t border-neutral-100 text-right">
              <button
                type="button"
                onClick={cerrar}
                className="bg-primary text-white text-sm font-semibold px-4 py-2 rounded-lg hover:bg-primary/90"
              >
                Cerrar
              </button>
            </div>
          </div>
        </div>
      )}
    </>
  )
}
