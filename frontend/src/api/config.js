import service from './index'

export async function getLocalConfig() {
  const response = await service({
    url: '/api/config/local',
    method: 'get'
  })
  return response.data
}

export async function saveLocalConfig(values) {
  const response = await service({
    url: '/api/config/local',
    method: 'post',
    data: { values }
  })
  return response.data
}
